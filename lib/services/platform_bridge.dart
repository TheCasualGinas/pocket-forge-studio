import 'dart:io';
import 'package:flutter/services.dart';

/// Native Android bridge for All Files storage permission, opening project folders
/// in external File Managers, and launching the system APK installer for Auto-Update.
class PlatformBridge {
  static const MethodChannel _channel = MethodChannel('com.pocketforge/platform');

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
}
