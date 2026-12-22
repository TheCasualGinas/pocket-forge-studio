import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pocket_forge/data/demo_projects.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/services/platform_bridge.dart';
import 'package:pocket_forge/services/project_storage.dart';
import 'package:pocket_forge/services/update_service.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/studio_home_screen.dart';

/// App Startup Hub: Empty Project, New Project, Divider, Recent Projects list,
/// Open in Folder, Android All-Files Storage setup, and In-App GitHub Auto-Update.
class ProjectHubScreen extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;
  final bool autoCheckUpdateOnStart;

  const ProjectHubScreen({
    super.key,
    required this.controller,
    required this.strings,
    this.autoCheckUpdateOnStart = true,
  });

  @override
  State<ProjectHubScreen> createState() => _ProjectHubScreenState();
}

class _ProjectHubScreenState extends State<ProjectHubScreen> {
  UpdateInfo? _availableUpdate;
  bool _checkingUpdate = false;
  bool _hasAllFiles = false;

  @override
  void initState() {
    super.initState();
    _refreshPermissions();
    if (widget.autoCheckUpdateOnStart) {
      _checkUpdate(silent: true);
    }
  }

  Future<void> _refreshPermissions() async {
    final granted = await PlatformBridge.hasAllFilesPermission();
    if (mounted) {
      setState(() => _hasAllFiles = granted);
    }
  }

  Future<void> _checkUpdate({bool silent = false}) async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    final info = await UpdateService.checkForUpdate();
    if (!mounted) return;
    setState(() {
      _checkingUpdate = false;
      _availableUpdate = info;
    });
    if (info != null && !silent) {
      await _showUpdateDialog(info);
    } else if (info == null && !silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${widget.strings.t('up_to_date')} (v${UpdateService.currentVersion})'),
        ),
      );
    }
  }

  Future<void> _showUpdateDialog(UpdateInfo info) async {
    final s = widget.strings;
    double? downloadProgress;
    bool installing = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: !installing,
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
                  style: const TextStyle(fontSize: 16),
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
                      color: Color(0xFF2CE8F5), fontWeight: FontWeight.bold),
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
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
                if (info.releaseNotes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    info.releaseNotes.length > 400
                        ? '${info.releaseNotes.substring(0, 400)}...'
                        : info.releaseNotes,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
                if (downloadProgress != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${s.t('downloading_apk')} ${(downloadProgress! * 100).round()}%',
                    style: const TextStyle(fontSize: 12, color: Color(0xFFFEE761)),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: downloadProgress),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: installing ? null : () => Navigator.of(ctx).pop(),
              child: Text(s.t('cancel')),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF3E8948),
              ),
              onPressed: installing || info.apkUrl == null
                  ? null
                  : () async {
                      setD(() {
                        installing = true;
                        downloadProgress = 0.0;
                      });
                      await widget.controller.saveCurrentProject();
                      final ok = await UpdateService.downloadAndInstall(
                        info,
                        onProgress: (p) => setD(() => downloadProgress = p),
                      );
                      if (ctx.mounted) {
                        setD(() => installing = false);
                        if (ok) Navigator.of(ctx).pop();
                      }
                    },
              icon: const Icon(Icons.download),
              label: Text(s.t('update_now')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openStudio(GameProject proj) async {
    await widget.controller.openProject(proj);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudioHomeScreen(
          controller: widget.controller,
          strings: widget.strings,
        ),
      ),
    );
    if (mounted) {
      await widget.controller.reloadProjectList();
    }
  }

  Future<void> _createEmpty() async {
    final empty = DemoProjects.createEmptyProject(
      name: 'Empty Game ${widget.controller.projects.length + 1}',
    );
    await widget.controller.createAndOpenProject(empty);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudioHomeScreen(
          controller: widget.controller,
          strings: widget.strings,
        ),
      ),
    );
    if (mounted) {
      await widget.controller.reloadProjectList();
    }
  }

  Future<void> _showNewProjectWizard() async {
    final s = widget.strings;
    String name = 'My Retro Game';
    int w = 256;
    int h = 144;
    SceneType genre = SceneType.topDown;
    bool useDemo = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Text(s.t('new_project')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  decoration: InputDecoration(labelText: s.t('name')),
                  onChanged: (v) => name = v,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: '${w}x$h',
                  decoration: InputDecoration(labelText: s.t('resolution')),
                  items: const [
                    DropdownMenuItem(value: '256x144', child: Text('256 × 144 (Retro 16:9)')),
                    DropdownMenuItem(value: '320x180', child: Text('320 × 180 (HD Pixel 16:9)')),
                  ],
                  onChanged: (v) => setD(() {
                    if (v == '320x180') {
                      w = 320;
                      h = 180;
                    } else {
                      w = 256;
                      h = 144;
                    }
                  }),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.t('demo_project'),
                      style: const TextStyle(fontSize: 13)),
                  value: useDemo,
                  onChanged: (v) => setD(() => useDemo = v),
                ),
                if (!useDemo) ...[
                  const SizedBox(height: 6),
                  DropdownButtonFormField<SceneType>(
                    isExpanded: true,
                    initialValue: genre,
                    decoration: InputDecoration(labelText: s.t('scene_type')),
                    items: SceneType.values
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(s.t('type_${t.name}'),
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setD(() => genre = v);
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(s.t('confirm')),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    final proj = useDemo
        ? (DemoProjects.createStarterDemo()
          ..id = 'demo_${DateTime.now().millisecondsSinceEpoch}'
          ..name = name.trim().isEmpty ? 'Pixel Quest Demo' : name.trim()
          ..resolutionWidth = w
          ..resolutionHeight = h)
        : DemoProjects.createBlankProject(
            name: name.trim().isEmpty ? 'My Retro Game' : name.trim(),
            resolutionWidth: w,
            resolutionHeight: h,
            initialType: genre,
          );
    await widget.controller.createAndOpenProject(proj);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudioHomeScreen(
          controller: widget.controller,
          strings: widget.strings,
        ),
      ),
    );
    if (mounted) {
      await widget.controller.reloadProjectList();
    }
  }

  Future<void> _importJsonProject() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null) return;
    try {
      final bytes = await picked.readAsBytes();
      final imported = GameProject.fromJsonString(utf8.decode(bytes));
      imported.id = 'imp_${DateTime.now().millisecondsSinceEpoch}';
      await widget.controller.createAndOpenProject(imported);
      if (mounted) {
        await _openStudio(imported);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid project JSON: $e')),
        );
      }
    }
  }

  Future<void> _openProjectFolder(GameProject proj) async {
    await widget.controller.storage.ensureProjectFolders(proj);
    final path = proj.folderPath;
    if (path == null) return;
    final opened = await PlatformBridge.openFolder(path);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Folder: $path')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, widget.strings]),
      builder: (context, _) {
        final s = widget.strings;
        final projects = widget.controller.projects;

        return Scaffold(
          backgroundColor: const Color(0xFF0E101A),
          appBar: AppBar(
            backgroundColor: const Color(0xFF141829),
            title: Row(
              children: [
                const Icon(Icons.videogame_asset, color: Color(0xFF2CE8F5)),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'PocketForge Studio',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF262B44),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'v${UpdateService.currentVersion}',
                    style: TextStyle(fontSize: 10, color: Color(0xFFFEE761)),
                  ),
                ),
              ],
            ),
            actions: [
              // Auto-Update Check button with indicator badge
              IconButton(
                tooltip: s.t('check_update'),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      _checkingUpdate ? Icons.sync : Icons.system_update,
                      color: _availableUpdate != null
                          ? const Color(0xFF63C74D)
                          : Colors.white70,
                    ),
                    if (_availableUpdate != null)
                      const Positioned(
                        right: -2,
                        top: -2,
                        child: CircleAvatar(
                          radius: 4,
                          backgroundColor: Color(0xFF63C74D),
                        ),
                      ),
                  ],
                ),
                onPressed: () {
                  if (_availableUpdate != null) {
                    _showUpdateDialog(_availableUpdate!);
                  } else {
                    _checkUpdate(silent: false);
                  }
                },
              ),
              TextButton(
                onPressed: () => s.toggle(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF262B44),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF5A6988)),
                  ),
                  child: Text(
                    s.isVi ? 'VI' : 'EN',
                    style: const TextStyle(
                      color: Color(0xFF2CE8F5),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: widget.controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    // Update available banner
                    if (_availableUpdate != null)
                      Card(
                        color: const Color(0xFF1A2F23),
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const Icon(Icons.new_releases,
                              color: Color(0xFF63C74D)),
                          title: Text(
                            '${s.t('update_available')} v${_availableUpdate!.version}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            s.t('update_safe_note'),
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF3E8948)),
                            onPressed: () =>
                                _showUpdateDialog(_availableUpdate!),
                            child: Text(s.t('update_now')),
                          ),
                        ),
                      ),

                    // Storage root bar (Public /storage/emulated/0/PocketForge)
                    Card(
                      color: const Color(0xFF171C30),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            Icon(
                              _hasAllFiles ? Icons.folder_shared : Icons.folder,
                              color: _hasAllFiles
                                  ? const Color(0xFF63C74D)
                                  : const Color(0xFFFEAE34),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _hasAllFiles
                                    ? s.t('storage_ready')
                                    : s.t('grant_storage'),
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white70),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!_hasAllFiles)
                              TextButton(
                                onPressed: () async {
                                  await PlatformBridge
                                      .requestAllFilesPermission();
                                  await Future<void>.delayed(
                                      const Duration(milliseconds: 400));
                                  await _refreshPermissions();
                                  await widget.controller.reloadProjectList();
                                },
                                child: Text(s.t('confirm'),
                                    style: const TextStyle(fontSize: 12)),
                              )
                            else
                              IconButton(
                                icon: const Icon(Icons.folder_open,
                                    size: 18, color: Color(0xFF2CE8F5)),
                                tooltip: s.t('open_in_folder'),
                                onPressed: () => PlatformBridge.openFolder(
                                    ProjectStorage.publicAndroidRoot),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // Top Creation Menu: Empty Project & New Project
                    Row(
                      children: [
                        Expanded(
                          child: _HubActionCard(
                            icon: Icons.note_add_outlined,
                            color: const Color(0xFF2CE8F5),
                            title: s.t('empty_project'),
                            subtitle: s.t('empty_project_sub'),
                            onTap: _createEmpty,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _HubActionCard(
                            icon: Icons.auto_awesome,
                            color: const Color(0xFFFEE761),
                            title: s.t('new_project'),
                            subtitle: s.t('new_project_sub'),
                            onTap: _showNewProjectWizard,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _importJsonProject,
                            icon: const Icon(Icons.file_upload, size: 18),
                            label: Text(s.t('import_json')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final root = await widget.controller.storage
                                  .resolveRootDir();
                              final opened =
                                  await PlatformBridge.openFolder(root.path);
                              if (!opened && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Folder: ${root.path}')),
                                );
                              }
                            },
                            icon: const Icon(Icons.folder_open, size: 18),
                            label: Text(s.t('open_in_folder')),
                          ),
                        ),
                      ],
                    ),

                    // Clear Divider between Creation Actions and Existing Projects
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: Color(0xFF2E3656), thickness: 1.5),
                    ),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.t('recent_projects')} (${projects.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.refresh, size: 18),
                          onPressed: () =>
                              widget.controller.reloadProjectList(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    for (final proj in projects)
                      Card(
                        color: const Color(0xFF1A2036),
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFF2E3656)),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openStudio(proj),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF111526),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.sports_esports,
                                        color: Color(0xFF2CE8F5),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            proj.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${proj.resolutionWidth}×${proj.resolutionHeight} • ${proj.scenes.length} scenes • ${proj.sprites.length} sprites',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.white60,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right,
                                        color: Colors.white54),
                                  ],
                                ),
                                if (proj.folderPath != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    proj.folderPath!,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.white38,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () => _openProjectFolder(proj),
                                      icon: const Icon(Icons.folder_open,
                                          size: 16, color: Color(0xFFFEE761)),
                                      label: Text(
                                        s.t('open_in_folder'),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFFFEE761)),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      icon: const Icon(Icons.copy,
                                          size: 17, color: Colors.white70),
                                      tooltip: s.t('duplicate'),
                                      onPressed: () async {
                                        final copy = proj.clone()
                                          ..id =
                                              'copy_${DateTime.now().millisecondsSinceEpoch}'
                                          ..name = '${proj.name} (Copy)'
                                          ..folderPath = null;
                                        await widget.controller.storage
                                            .saveProject(copy);
                                        await widget.controller
                                            .reloadProjectList();
                                      },
                                    ),
                                    if (projects.length > 1)
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline,
                                            size: 18, color: Colors.redAccent),
                                        tooltip: s.t('delete'),
                                        onPressed: () => widget.controller
                                            .deleteProject(proj.id),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _HubActionCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C2138),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Colors.white60),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
