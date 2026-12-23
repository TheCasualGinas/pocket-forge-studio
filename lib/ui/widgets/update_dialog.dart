import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/services/platform_bridge.dart';
import 'package:pocket_forge/services/update_service.dart';

/// Shared helper to check for updates and show clear feedback (never confusing errors with "up to date").
Future<UpdateCheckResult> checkAndPromptUpdate(
  BuildContext context, {
  required AppStrings strings,
  Future<void> Function()? onBeforeInstall,
  bool silent = false,
}) async {
  final result = await UpdateService.checkForUpdateDetailed();
  if (!context.mounted) return result;

  if (result.hasUpdate && !silent) {
    await showAppUpdateDialog(
      context,
      strings: strings,
      info: result.info!,
      onBeforeInstall: onBeforeInstall,
    );
  } else if (!silent) {
    if (result.status == UpdateCheckStatus.upToDate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${strings.t('up_to_date')} (v${UpdateService.currentVersion})',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF7A1F2B),
          duration: const Duration(seconds: 7),
          content: Text(
            '${strings.t('update_check_failed')}: ${result.errorMessage ?? 'Network error'}',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          action: SnackBarAction(
            label: 'GitHub',
            textColor: const Color(0xFFFEE761),
            onPressed: () => PlatformBridge.openUrl(
              'https://github.com/${UpdateService.repoOwner}/${UpdateService.repoName}/releases/latest',
            ),
          ),
        ),
      );
    }
  }
  return result;
}

/// Interactive in-app APK update dialog with streaming progress, Android 8+ install permission
/// guidance, instant install from already-downloaded APK, and browser fallback.
Future<void> showAppUpdateDialog(
  BuildContext context, {
  required AppStrings strings,
  required UpdateInfo info,
  Future<void> Function()? onBeforeInstall,
}) async {
  final s = strings;
  double? downloadProgress;
  bool busy = false;
  String? errorMsg;
  bool needsPermission = false;
  String? downloadedApkPath;

  await showDialog<void>(
    context: context,
    barrierDismissible: !busy,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        backgroundColor: const Color(0xFF171B2E),
        title: Row(
          children: [
            const Icon(Icons.system_update, color: Color(0xFF63C74D)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${s.t('update_available')} (v${info.version})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'v${UpdateService.currentVersion} → v${info.version}',
                style: const TextStyle(
                  color: Color(0xFF2CE8F5),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF111526),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF3E8948)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user,
                        size: 18, color: Color(0xFF63C74D)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t('update_safe_note'),
                        style:
                            const TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
              if (info.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  info.releaseNotes.length > 420
                      ? '${info.releaseNotes.substring(0, 420)}...'
                      : info.releaseNotes,
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
              if (downloadProgress != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${s.t('downloading_apk')} ${(downloadProgress! * 100).round()}%',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFFFEE761)),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: downloadProgress),
              ],
              if (needsPermission) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2214),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFEAE34)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.t('install_perm_needed'),
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFFEE761)),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await PlatformBridge.requestInstallPackagesPermission();
                        },
                        icon: const Icon(Icons.settings,
                            size: 16, color: Color(0xFFFEAE34)),
                        label: Text(s.t('grant_install_perm')),
                      ),
                    ],
                  ),
                ),
              ],
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(
                  '${s.t('update_download_failed')}: $errorMsg',
                  style:
                      const TextStyle(fontSize: 12, color: Colors.redAccent),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => PlatformBridge.openUrl(
                    info.apkUrl ?? info.releasePageUrl,
                  ),
                  icon: const Icon(Icons.open_in_browser, size: 16),
                  label: Text(s.t('open_in_browser')),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.of(ctx).pop(),
            child: Text(s.t('cancel')),
          ),
          if (downloadedApkPath != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF3E8948),
              ),
              onPressed: busy
                  ? null
                  : () async {
                      setD(() {
                        busy = true;
                        errorMsg = null;
                      });
                      final res = await UpdateService.installDownloadedApk(
                        downloadedApkPath!,
                      );
                      if (!ctx.mounted) return;
                      setD(() {
                        busy = false;
                        needsPermission = res.needsInstallPermission;
                        errorMsg = res.errorMessage;
                      });
                      if (res.ok) Navigator.of(ctx).pop();
                    },
              icon: const Icon(Icons.install_mobile),
              label: Text(s.t('install_downloaded')),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF3E8948),
              ),
              onPressed: busy || info.apkUrl == null
                  ? null
                  : () async {
                      setD(() {
                        busy = true;
                        downloadProgress = 0.0;
                        errorMsg = null;
                        needsPermission = false;
                      });
                      if (onBeforeInstall != null) {
                        await onBeforeInstall();
                      }
                      final res = await UpdateService.downloadAndInstallDetailed(
                        info,
                        onProgress: (p) {
                          if (ctx.mounted) {
                            setD(() => downloadProgress = p);
                          }
                        },
                      );
                      if (!ctx.mounted) return;
                      setD(() {
                        busy = false;
                        needsPermission = res.needsInstallPermission;
                        downloadedApkPath = res.downloadedApkPath;
                        errorMsg = res.errorMessage;
                      });
                      if (res.ok) Navigator.of(ctx).pop();
                    },
              icon: const Icon(Icons.download),
              label: Text(s.t('update_now')),
            ),
        ],
      ),
    ),
  );
}
