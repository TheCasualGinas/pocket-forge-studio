import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pocket_forge/services/platform_bridge.dart';

class UpdateInfo {
  final String version;
  final String title;
  final String releaseNotes;
  final String? apkUrl;
  final String releasePageUrl;

  const UpdateInfo({
    required this.version,
    required this.title,
    required this.releaseNotes,
    required this.apkUrl,
    required this.releasePageUrl,
  });
}

/// Checks GitHub Releases for newer PocketForge Studio versions, downloads the APK
/// with progress reporting, and triggers Android's package installer without touching user projects.
class UpdateService {
  static const String currentVersion = '0.3.0';
  static const String repoOwner = 'TheCasualGinas';
  static const String repoName = 'pocket-forge-studio';

  static Uri get latestReleaseApi => Uri.parse(
        'https://api.github.com/repos/$repoOwner/$repoName/releases/latest',
      );

  /// Compares two semantic version strings (e.g. 'v0.3.0' vs '0.2.0').
  static bool isNewerVersion(String latestRaw, String currentRaw) {
    List<int> parse(String s) {
      final clean = s.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
      return clean.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    }

    final a = parse(latestRaw);
    final b = parse(currentRaw);
    final maxLen = a.length > b.length ? a.length : b.length;
    for (int i = 0; i < maxLen; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av > bv) return true;
      if (av < bv) return false;
    }
    return false;
  }

  /// Extracts an APK download URL from GitHub Release JSON (supports both release assets and raw links in notes).
  static UpdateInfo? parseReleaseJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] as String? ?? '').trim();
    if (tag.isEmpty) return null;
    final body = json['body'] as String? ?? '';
    String? apkUrl;

    final assets = json['assets'] as List<dynamic>? ?? [];
    for (final item in assets) {
      if (item is Map<String, dynamic>) {
        final url = item['browser_download_url'] as String? ?? '';
        if (url.toLowerCase().endsWith('.apk')) {
          apkUrl = url;
          break;
        }
      }
    }

    // Fallback: extract direct GitHub raw APK URL from release notes
    if (apkUrl == null) {
      final match = RegExp(r'https://github\.com/[^\s\)\"<>]+\.apk').firstMatch(body);
      if (match != null) {
        apkUrl = match.group(0);
      }
    }

    return UpdateInfo(
      version: tag.replaceFirst(RegExp(r'^[vV]'), ''),
      title: (json['name'] as String? ?? tag).trim(),
      releaseNotes: body,
      apkUrl: apkUrl,
      releasePageUrl: json['html_url'] as String? ??
          'https://github.com/$repoOwner/$repoName/releases/latest',
    );
  }

  /// Queries GitHub Releases API and returns [UpdateInfo] if a newer version is available.
  static Future<UpdateInfo?> checkForUpdate() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(latestReleaseApi);
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'PocketForge-Studio/$currentVersion');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final raw = await res.transform(utf8.decoder).join();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final info = parseReleaseJson(json);
      if (info == null) return null;
      return isNewerVersion(info.version, currentVersion) ? info : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads the APK to app cache directory with streaming progress and triggers Android installer.
  static Future<bool> downloadAndInstall(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final urlStr = info.apkUrl;
    if (urlStr == null || urlStr.isEmpty) return false;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(urlStr));
      req.headers.set('User-Agent', 'PocketForge-Studio/$currentVersion');
      final res = await req.close();
      if (res.statusCode != 200) return false;

      final cacheDir = await getTemporaryDirectory();
      final outFile = File('${cacheDir.path}/PocketForge-v${info.version}.apk');
      final sink = outFile.openWrite();
      final total = res.contentLength;
      int received = 0;

      await for (final chunk in res) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      onProgress?.call(1.0);

      return await PlatformBridge.installApk(outFile.path);
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
