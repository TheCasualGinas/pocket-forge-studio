import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/services/project_storage.dart';
import 'package:pocket_forge/services/update_service.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/assets_editor_tab.dart';
import 'package:pocket_forge/ui/screens/event_editor_tab.dart';
import 'package:pocket_forge/ui/screens/playtest_screen.dart';
import 'package:pocket_forge/ui/screens/project_tab.dart';
import 'package:pocket_forge/ui/screens/scene_editor_tab.dart';
import 'package:pocket_forge/ui/screens/world_canvas_tab.dart';
import 'package:pocket_forge/ui/widgets/update_dialog.dart';
import 'package:pocket_forge/ui/widgets/view_size_dialog.dart';

enum _StudioSection { world, sceneDetail, assets, projectSettings }

/// Minimalist Studio Shell:
/// - Main screen has a SINGLE sleek top Project Menu Bar and a full-screen infinite World Canvas!
/// - Contextual toolbars appear ONLY for the section/scene/tool the user taps.
/// - Live Auto-Save indicator + Undo/Redo + Rolling Backups right in the top bar.
class StudioHomeScreen extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;

  const StudioHomeScreen({
    super.key,
    required this.controller,
    required this.strings,
  });

  @override
  State<StudioHomeScreen> createState() => _StudioHomeScreenState();
}

class _StudioHomeScreenState extends State<StudioHomeScreen> {
  _StudioSection _section = _StudioSection.world;
  int _sceneDetailMode = 0; // 0 = Map & Layers, 1 = Objects & Camera, 2 = Events

  void _openSceneDetail(GameScene scene, int mode) {
    widget.controller.selectScene(scene.id);
    setState(() {
      _section = _StudioSection.sceneDetail;
      _sceneDetailMode = mode;
    });
  }

  Future<void> _showBackupsDialog(BuildContext context, AppStrings s) async {
    List<ProjectBackupInfo> backups =
        await widget.controller.listCurrentProjectBackups();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.history, color: Color(0xFF2CE8F5)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.t('backups'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await widget.controller
                          .saveCurrentProject(forceBackup: true);
                      backups = await widget.controller
                          .listCurrentProjectBackups();
                      setM(() {});
                    },
                    icon: const Icon(Icons.add_circle_outline, size: 16),
                    label: Text(s.t('create_backup'),
                        style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (backups.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      s.t('no_backups'),
                      style: const TextStyle(color: Colors.white54),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: backups.length,
                    itemBuilder: (_, i) {
                      final b = backups[i];
                      final kb = (b.sizeBytes / 1024).toStringAsFixed(1);
                      final ts =
                          '${b.modifiedAt.hour.toString().padLeft(2, '0')}:${b.modifiedAt.minute.toString().padLeft(2, '0')}:${b.modifiedAt.second.toString().padLeft(2, '0')}';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.restore,
                            size: 18, color: Color(0xFFFEE761)),
                        title: Text(b.fileName,
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis),
                        subtitle: Text('$ts • ${kb}KB',
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white54)),
                        trailing: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () async {
                            final ok =
                                await widget.controller.restoreBackup(b);
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                              if (ok) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(s.t('backup_restored'))),
                                );
                              }
                            }
                          },
                          child: Text(s.t('restore_backup'),
                              style: const TextStyle(fontSize: 11)),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AppStrings s) {
    switch (_section) {
      case _StudioSection.world:
        return WorldCanvasTab(
          controller: widget.controller,
          strings: s,
          onOpenSceneDetail: _openSceneDetail,
        );

      case _StudioSection.sceneDetail:
        return Column(
          children: [
            // Ultra-compact contextual mode switcher inside Scene: Map | Object | Events
            Container(
              height: 40,
              color: const Color(0xFF121626),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  _ModeTabPill(
                    icon: Icons.layers,
                    label: s.t('mode_map'),
                    selected: _sceneDetailMode == 0,
                    color: const Color(0xFF2CE8F5),
                    onTap: () => setState(() => _sceneDetailMode = 0),
                  ),
                  const SizedBox(width: 6),
                  _ModeTabPill(
                    icon: Icons.person_pin_circle,
                    label: s.t('mode_objects'),
                    selected: _sceneDetailMode == 1,
                    color: const Color(0xFF63C74D),
                    onTap: () => setState(() => _sceneDetailMode = 1),
                  ),
                  const SizedBox(width: 6),
                  _ModeTabPill(
                    icon: Icons.bolt,
                    label: s.t('mode_events'),
                    selected: _sceneDetailMode == 2,
                    color: const Color(0xFFFEE761),
                    onTap: () => setState(() => _sceneDetailMode = 2),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _sceneDetailMode == 2
                  ? EventEditorTab(
                      controller: widget.controller,
                      strings: s,
                    )
                  : SceneEditorTab(
                      controller: widget.controller,
                      strings: s,
                      initialTool: _sceneDetailMode == 1
                          ? SceneEditTool.actor
                          : SceneEditTool.tile,
                      onJumpToEvents: () => setState(() => _sceneDetailMode = 2),
                      onSceneDeleted: () =>
                          setState(() => _section = _StudioSection.world),
                    ),
            ),
          ],
        );

      case _StudioSection.assets:
        return AssetsEditorTab(
          controller: widget.controller,
          strings: s,
        );

      case _StudioSection.projectSettings:
        return ProjectTab(
          controller: widget.controller,
          strings: s,
          onOpenBackups: () => _showBackupsDialog(context, s),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, widget.strings]),
      builder: (context, _) {
        final s = widget.strings;
        final proj = widget.controller.project;

        if (widget.controller.isLoading || proj == null) {
          return const Scaffold(
            backgroundColor: Color(0xFF0E101A),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final isSubView = _section != _StudioSection.world;
        final titleText = switch (_section) {
          _StudioSection.world => proj.name,
          _StudioSection.sceneDetail =>
            widget.controller.currentScene?.name ?? proj.name,
          _StudioSection.assets => s.t('tab_assets'),
          _StudioSection.projectSettings => s.t('project_settings'),
        };

        return Scaffold(
          backgroundColor: const Color(0xFF0A0C14),
          // Single sleek, compact Top Menu Bar for the whole Project!
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: AppBar(
              toolbarHeight: 46,
              backgroundColor: const Color(0xFF141829),
              elevation: 0,
              titleSpacing: 4,
              leading: isSubView
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back, size: 20),
                      tooltip: s.t('back_to_world'),
                      onPressed: () =>
                          setState(() => _section = _StudioSection.world),
                    )
                  : PopupMenuButton<String>(
                      icon: const Icon(Icons.menu, size: 21),
                      color: const Color(0xFF1B2138),
                      onSelected: (choice) async {
                        switch (choice) {
                          case 'hub':
                            await widget.controller.saveCurrentProject();
                            if (context.mounted && Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            break;
                          case 'assets':
                            setState(() => _section = _StudioSection.assets);
                            break;
                          case 'view_size':
                            await showViewSizeDialog(
                              context: context,
                              controller: widget.controller,
                              strings: s,
                            );
                            break;
                          case 'settings':
                            setState(
                                () => _section = _StudioSection.projectSettings);
                            break;
                          case 'backups':
                            await _showBackupsDialog(context, s);
                            break;
                          case 'update':
                            await checkAndPromptUpdate(
                              context,
                              strings: s,
                              onBeforeInstall: () =>
                                  widget.controller.saveCurrentProject(),
                            );
                            break;
                          case 'lang':
                            s.toggle();
                            break;
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'assets',
                          child: Row(
                            children: [
                              const Icon(Icons.animation, size: 17),
                              const SizedBox(width: 8),
                              Text(s.t('tab_assets')),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'view_size',
                          child: Row(
                            children: [
                              const Icon(Icons.aspect_ratio,
                                  size: 17, color: Color(0xFF2CE8F5)),
                              const SizedBox(width: 8),
                              Text(
                                '${s.t('view_size')} (${proj.resolutionWidth}×${proj.resolutionHeight})',
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'settings',
                          child: Row(
                            children: [
                              const Icon(Icons.tune, size: 17),
                              const SizedBox(width: 8),
                              Text('${s.t('tab_project')} & Export'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'backups',
                          child: Row(
                            children: [
                              const Icon(Icons.history, size: 17),
                              const SizedBox(width: 8),
                              Text(s.t('backups')),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'update',
                          child: Row(
                            children: [
                              const Icon(Icons.system_update,
                                  size: 17, color: Color(0xFF63C74D)),
                              const SizedBox(width: 8),
                              Text(
                                '${s.t('check_update')} (v${UpdateService.currentVersion})',
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'lang',
                          child: Row(
                            children: [
                              const Icon(Icons.translate, size: 17),
                              const SizedBox(width: 8),
                              Text('Language: ${s.isVi ? 'Tiếng Việt' : 'English'}'),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'hub',
                          child: Row(
                            children: [
                              const Icon(Icons.home_outlined, size: 17),
                              const SizedBox(width: 8),
                              Text(s.t('back_to_hub')),
                            ],
                          ),
                        ),
                      ],
                    ),
              title: GestureDetector(
                onTap: () {
                  if (_section == _StudioSection.world) {
                    setState(() => _section = _StudioSection.projectSettings);
                  }
                },
                child: Text(
                  titleText,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              actions: [
                // Subtle Auto-Save / Backup status icon (tap to open Backups!)
                IconButton(
                  tooltip: widget.controller.isSaving
                      ? s.t('saving')
                      : s.t('auto_saved'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: widget.controller.isSaving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_done_outlined,
                          size: 18, color: Color(0xFF63C74D)),
                  onPressed: () => _showBackupsDialog(context, s),
                ),
                // Compact Undo
                IconButton(
                  tooltip: s.t('undo'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: Icon(
                    Icons.undo,
                    size: 19,
                    color: widget.controller.canUndo
                        ? Colors.white
                        : Colors.white24,
                  ),
                  onPressed: widget.controller.canUndo
                      ? () => widget.controller.undo()
                      : null,
                ),
                // Compact Redo (shown only when available to keep bar ultra-minimal)
                if (widget.controller.canRedo)
                  IconButton(
                    tooltip: s.t('redo'),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: const Icon(Icons.redo, size: 19, color: Colors.white),
                    onPressed: () => widget.controller.redo(),
                  ),
                // Compact Play Button
                Padding(
                  padding: const EdgeInsets.only(right: 8, left: 4),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3E8948),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(44, 30),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      if (proj.scenes.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.t('need_scene_to_play'))),
                        );
                        return;
                      }
                      await widget.controller.saveCurrentProject();
                      if (!context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlaytestScreen(
                            project: proj,
                            cache: widget.controller.imageCache,
                            strings: s,
                            initialSceneId:
                                _section == _StudioSection.sceneDetail
                                    ? widget.controller.currentScene?.id
                                    : proj.startSceneId,
                          ),
                        ),
                      );
                    },
                    child: const Icon(Icons.play_arrow, size: 18),
                  ),
                ),
              ],
            ),
          ),
          body: _buildBody(s),
        );
      },
    );
  }
}

class _ModeTabPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _ModeTabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.18)
                : const Color(0xFF191E33),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? color : const Color(0xFF2B3352),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: selected ? color : Colors.white60),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    color: selected ? color : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
