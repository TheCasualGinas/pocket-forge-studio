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

enum UpdateCheckStatus { updateAvailable, upToDate, error }

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final UpdateInfo? info;
  final String? errorMessage;

  const UpdateCheckResult({
    required this.status,
    this.info,
    this.errorMessage,
  });

  bool get hasUpdate => status == UpdateCheckStatus.updateAvailable && info != null;
}

class UpdateInstallResult {
  final bool ok;
  final bool needsInstallPermission;
  final String? downloadedApkPath;
  final String? errorMessage;

  const UpdateInstallResult({
    required this.ok,
    this.needsInstallPermission = false,
    this.downloadedApkPath,
    this.errorMessage,
  });
}

/// Checks for newer PocketForge Studio versions using a zero-rate-limit CDN manifest
/// (`apk-releases/latest.json`) with GitHub Web & API fallbacks, downloads & validates
/// the APK with progress reporting, checks Android install permission, and triggers the installer.
class UpdateService {
  static const String currentVersion = '0.3.1';
  static const String repoOwner = 'TheCasualGinas';
  static const String repoName = 'pocket-forge-studio';

  /// Zero-rate-limit CDN manifest hosted on the `apk-releases` branch.
  static Uri latestManifestUri({int? cacheBuster}) {
    final ts = cacheBuster ?? DateTime.now().millisecondsSinceEpoch;
    return Uri.parse(
      'https://raw.githubusercontent.com/$repoOwner/$repoName/apk-releases/latest.json?t=$ts',
    );
  }

  /// GitHub web JSON endpoint (not subject to the 60 req/hr unauthenticated API limit).
  static Uri get latestWebReleaseUri => Uri.parse(
        'https://github.com/$repoOwner/$repoName/releases/latest',
      );

  /// Standard GitHub Releases API endpoint (fallback).
  static Uri get latestReleaseApi => Uri.parse(
        'https://api.github.com/repos/$repoOwner/$repoName/releases/latest',
      );

  static String defaultDirectApkUrl(String version) {
    final clean = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
    return 'https://raw.githubusercontent.com/$repoOwner/$repoName/apk-releases/PocketForge-Studio-v$clean.apk';
  }

  /// Compares two semantic version strings (e.g. 'v0.3.1' vs '0.2.0').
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

  /// Parses our compact `latest.json` manifest hosted on `apk-releases`.
  static UpdateInfo? parseManifestJson(Map<String, dynamic> json) {
    final rawVer = (json['version'] as String? ?? json['tag_name'] as String? ?? '').trim();
    if (rawVer.isEmpty) return null;
    final cleanVer = rawVer.replaceFirst(RegExp(r'^[vV]'), '');
    final apkUrl = (json['apkUrl'] as String? ?? '').trim();
    return UpdateInfo(
      version: cleanVer,
      title: (json['title'] as String? ?? 'PocketForge Studio v$cleanVer').trim(),
      releaseNotes: (json['releaseNotes'] as String? ?? '').trim(),
      apkUrl: apkUrl.isNotEmpty ? apkUrl : defaultDirectApkUrl(cleanVer),
      releasePageUrl: (json['releasePageUrl'] as String? ?? '').trim().isNotEmpty
          ? (json['releasePageUrl'] as String).trim()
          : 'https://github.com/$repoOwner/$repoName/releases/tag/v$cleanVer',
    );
  }

  /// Extracts an APK download URL from GitHub Release JSON (supports both release assets and raw links in notes).
  static UpdateInfo? parseReleaseJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] as String? ?? '').trim();
    if (tag.isEmpty) return null;
    final cleanVer = tag.replaceFirst(RegExp(r'^[vV]'), '');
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

    // Fallback: extract direct GitHub / raw.githubusercontent APK URL from release notes
    if (apkUrl == null) {
      final match = RegExp(
        r'https://(?:github\.com|raw\.githubusercontent\.com)/[^\s\)\"<>]+\.apk',
      ).firstMatch(body);
      if (match != null) {
        apkUrl = match.group(0);
      }
    }

    apkUrl ??= defaultDirectApkUrl(cleanVer);

    return UpdateInfo(
      version: cleanVer,
      title: (json['name'] as String? ?? tag).trim(),
      releaseNotes: body,
      apkUrl: apkUrl,
      releasePageUrl: json['html_url'] as String? ??
          'https://github.com/$repoOwner/$repoName/releases/tag/v$cleanVer',
    );
  }

  /// Detailed update check that NEVER mistakes network/rate-limit errors for "up to date".
  static Future<UpdateCheckResult> checkForUpdateDetailed({
    String? installedVersion,
  }) async {
    final current = installedVersion ?? currentVersion;
    final errors = <String>[];

    // Tier 1: Zero-rate-limit CDN latest.json manifest on apk-releases branch
    final manifestRes = await _fetchJson(latestManifestUri());
    if (manifestRes.$1 != null) {
      final info = parseManifestJson(manifestRes.$1!);
      if (info != null) {
        return _evaluateVersion(info, current);
      }
    } else if (manifestRes.$2 != null) {
      errors.add('Manifest: ${manifestRes.$2}');
    }

    // Tier 2: GitHub web JSON endpoint (no 60/hr API rate limit)
    final webRes = await _fetchJson(
      latestWebReleaseUri,
      acceptHeader: 'application/json',
    );
    if (webRes.$1 != null) {
      final info = parseReleaseJson(webRes.$1!);
      if (info != null) {
        return _evaluateVersion(info, current);
      }
    } else if (webRes.$2 != null) {
      errors.add('Web: ${webRes.$2}');
    }

    // Tier 3: Standard GitHub Releases API fallback
    final apiRes = await _fetchJson(
      latestReleaseApi,
      acceptHeader: 'application/vnd.github+json',
    );
    if (apiRes.$1 != null) {
      final info = parseReleaseJson(apiRes.$1!);
      if (info != null) {
        return _evaluateVersion(info, current);
      }
    } else if (apiRes.$2 != null) {
      errors.add('API: ${apiRes.$2}');
    }

    return UpdateCheckResult(
      status: UpdateCheckStatus.error,
      errorMessage: errors.isEmpty ? 'Network error' : errors.first,
    );
  }

  static UpdateCheckResult _evaluateVersion(UpdateInfo info, String current) {
    if (isNewerVersion(info.version, current)) {
      return UpdateCheckResult(
        status: UpdateCheckStatus.updateAvailable,
        info: info,
      );
    }
    return UpdateCheckResult(
      status: UpdateCheckStatus.upToDate,
      info: info,
    );
  }

  static Future<(Map<String, dynamic>?, String?)> _fetchJson(
    Uri uri, {
    String acceptHeader = 'application/json',
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(uri);
      req.headers.set('Accept', acceptHeader);
      req.headers.set('User-Agent', 'PocketForge-Studio/$currentVersion');
      req.headers.set('Cache-Control', 'no-cache');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        return (null, 'HTTP ${res.statusCode}');
      }
      final raw = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return (decoded, null);
      }
      return (null, 'Invalid JSON');
    } catch (e) {
      return (null, e.runtimeType.toString());
    } finally {
      client.close(force: true);
    }
  }

  /// Backward-compatible helper returning [UpdateInfo] if a newer version is available.
  static Future<UpdateInfo?> checkForUpdate() async {
    final res = await checkForUpdateDetailed();
    return res.hasUpdate ? res.info : null;
  }

  /// Downloads & verifies the APK, checks Android install permission, and launches the installer.
  static Future<UpdateInstallResult> downloadAndInstallDetailed(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final urlStr = info.apkUrl;
    if (urlStr == null || urlStr.isEmpty) {
      return const UpdateInstallResult(ok: false, errorMessage: 'Missing APK URL');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(urlStr));
      req.headers.set('User-Agent', 'PocketForge-Studio/$currentVersion');
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        return UpdateInstallResult(
          ok: false,
          errorMessage: 'HTTP ${res.statusCode}',
        );
      }

      final cacheDir = await getTemporaryDirectory();
      final outFile = File('${cacheDir.path}/PocketForge-v${info.version}.apk');
      if (await outFile.exists()) {
        await outFile.delete();
      }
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

      // Verify file size (> 1 MB) and ZIP/APK magic header (PK\x03\x04)
      final fileLen = await outFile.length();
      if (fileLen < 1000000) {
        return UpdateInstallResult(
          ok: false,
          errorMessage: 'Downloaded file too small (${(fileLen / 1024).round()} KB)',
        );
      }
      final raf = await outFile.open();
      final header = await raf.read(4);
      await raf.close();
      if (header.length < 4 ||
          header[0] != 0x50 ||
          header[1] != 0x4B ||
          header[2] != 0x03 ||
          header[3] != 0x04) {
        return const UpdateInstallResult(
          ok: false,
          errorMessage: 'Downloaded file is not a valid APK package',
        );
      }

      onProgress?.call(1.0);
      return await installDownloadedApk(outFile.path);
    } catch (e) {
      return UpdateInstallResult(ok: false, errorMessage: e.toString());
    } finally {
      client.close(force: true);
    }
  }

  /// Launches Android's package installer for an already-downloaded APK,
  /// checking "Install unknown apps" permission first on Android 8+.
  static Future<UpdateInstallResult> installDownloadedApk(String apkPath) async {
    final canInstall = await PlatformBridge.canRequestPackageInstalls();
    if (!canInstall) {
      return UpdateInstallResult(
        ok: false,
        needsInstallPermission: true,
        downloadedApkPath: apkPath,
      );
    }
    final launched = await PlatformBridge.installApk(apkPath);
    return UpdateInstallResult(
      ok: launched,
      downloadedApkPath: apkPath,
      errorMessage: launched ? null : 'Could not launch Android package installer',
    );
  }

  /// Backward-compatible wrapper.
  static Future<bool> downloadAndInstall(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final res = await downloadAndInstallDetailed(info, onProgress: onProgress);
    return res.ok;
  }
}
