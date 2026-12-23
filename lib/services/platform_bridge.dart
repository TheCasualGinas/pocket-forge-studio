import 'dart:io';
import 'package:flutter/services.dart';

class NativeHttpResult {
  final int statusCode;
  final String? body;
  final String? error;

  const NativeHttpResult({
    required this.statusCode,
    this.body,
    this.error,
  });

  bool get isOk => statusCode == 200 && body != null;
}

class NativeDownloadResult {
  final bool ok;
  final int bytes;
  final String? error;

  const NativeDownloadResult({
    required this.ok,
    this.bytes = 0,
    this.error,
  });
}

/// Native Android bridge for All Files storage permission, opening project folders
/// in external File Managers, system-proxy-aware HTTP / APK downloading, and
/// launching the system APK installer for Auto-Update.
class PlatformBridge {
  static const MethodChannel _channel = MethodChannel('com.pocketforge/platform');
  static void Function(double progress)? _activeDownloadListener;
  static bool _handlerRegistered = false;

  static void _ensureCallbackHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'downloadProgress') {
        final p = (call.arguments as num?)?.toDouble();
        if (p != null) {
          _activeDownloadListener?.call(p.clamp(0.0, 1.0));
        }
      }
    });
  }

  static Future<bool> hasAllFilesPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('hasAllFilesPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestAllFilesPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('requestAllFilesPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openFolder(String folderPath) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('openFolder', {'path': folderPath});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> installApk(String apkPath) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('installApk', {'path': apkPath});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> canRequestPackageInstalls() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _channel.invokeMethod<bool>('canRequestPackageInstalls');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestInstallPackagesPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('requestInstallPackagesPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openUrl(String url) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<NativeHttpResult?> nativeHttpGet(
    String url, {
    String accept = 'application/json',
    String userAgent = 'PocketForge-Studio',
  }) async {
    if (!Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'nativeHttpGet',
        {'url': url, 'accept': accept, 'userAgent': userAgent},
      );
      if (raw == null) return null;
      return NativeHttpResult(
        statusCode: (raw['statusCode'] as num?)?.toInt() ?? -1,
        body: raw['body'] as String?,
        error: raw['error'] as String?,
      );
    } catch (e) {
      return NativeHttpResult(statusCode: -1, error: e.toString());
    }
  }

  static Future<NativeDownloadResult?> nativeDownloadFile(
    String url,
    String destPath, {
    String userAgent = 'PocketForge-Studio',
    void Function(double progress)? onProgress,
  }) async {
    if (!Platform.isAndroid) return null;
    _ensureCallbackHandler();
    _activeDownloadListener = onProgress;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'nativeDownloadFile',
        {'url': url, 'destPath': destPath, 'userAgent': userAgent},
      );
      if (raw == null) return null;
      return NativeDownloadResult(
        ok: raw['ok'] == true,
        bytes: (raw['bytes'] as num?)?.toInt() ?? 0,
        error: raw['error'] as String?,
      );
    } catch (e) {
      return NativeDownloadResult(ok: false, error: e.toString());
    } finally {
      _activeDownloadListener = null;
    }
  }
}
