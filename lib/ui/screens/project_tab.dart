import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pocket_forge/data/demo_projects.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/services/update_service.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/widgets/update_dialog.dart';
import 'package:pocket_forge/ui/widgets/view_size_dialog.dart';

/// Project Manager, Resolution/HUD Settings, Variables/Flags, Backups, Auto-Update, and HTML/JSON Export.
class ProjectTab extends StatelessWidget {
  final EditorController controller;
  final AppStrings strings;
  final VoidCallback? onOpenBackups;

  const ProjectTab({
    super.key,
    required this.controller,
    required this.strings,
    this.onOpenBackups,
  });

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final proj = controller.project;
    if (proj == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Export, Share, Backups & Auto-Update Section
        Card(
          color: const Color(0xFF1C2138),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.t('export_share'),
                    style: const TextStyle(
                        color: Color(0xFF2CE8F5), fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF3E8948),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _exportHtml(context, proj),
                  icon: const Icon(Icons.public),
                  label: Text(s.t('export_html')),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _exportJson(context, proj),
                        icon: const Icon(Icons.file_download),
                        label: Text(s.t('export_json')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _importJson(context),
                        icon: const Icon(Icons.file_upload),
                        label: Text(s.t('import_json')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (onOpenBackups != null) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onOpenBackups,
                          icon: const Icon(Icons.history,
                              size: 18, color: Color(0xFFFEE761)),
                          label: Text(s.t('backups'),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => checkAndPromptUpdate(
                          context,
                          strings: s,
                          onBeforeInstall: () => controller.saveCurrentProject(),
                        ),
                        icon: const Icon(Icons.system_update,
                            size: 18, color: Color(0xFF63C74D)),
                        label: Text(
                          '${s.t('check_update')} (v${UpdateService.currentVersion})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Project Settings
        Card(
          color: const Color(0xFF1C2138),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('project_settings'),
                    style: const TextStyle(
                        color: Color(0xFFFEE761), fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                TextFormField(
                  key: ValueKey('proj_name_${proj.id}'),
                  initialValue: proj.name,
                  decoration: InputDecoration(labelText: s.t('name')),
                  onChanged: (v) {
                    proj.name = v;
                    controller.markDirty();
                  },
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => showProjectResolutionDialog(
                    context: context,
                    controller: controller,
                    strings: s,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141829),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF343D5E)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.aspect_ratio,
                            size: 19, color: Color(0xFF2CE8F5)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.t('project_resolution'),
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.white60),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${proj.resolutionWidth} × ${proj.resolutionHeight} px  •  ${(proj.resolutionWidth / proj.tileSize).ceil()}×${(proj.resolutionHeight / proj.tileSize).ceil()} tiles (${proj.tileSize}px)',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2CE8F5),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.edit,
                            size: 17, color: Colors.white54),
                      ],
                    ),
                  ),
                ),
                if (proj.scenes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue:
                        proj.scenes.any((sc) => sc.id == proj.startSceneId)
                            ? proj.startSceneId
                            : proj.scenes.first.id,
                    decoration: InputDecoration(labelText: s.t('start_scene')),
                    items: proj.scenes
                        .map((sc) => DropdownMenuItem(
                            value: sc.id,
                            child:
                                Text(sc.name, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        proj.startSceneId = v;
                        controller.markDirty();
                      }
                    },
                  ),
                ],
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: proj.fonts.any((f) => f.id == proj.defaultFontId)
                      ? proj.defaultFontId
                      : proj.fonts.first.id,
                  decoration: InputDecoration(labelText: s.t('default_font')),
                  items: proj.fonts
                      .map((f) => DropdownMenuItem(
                            value: f.id,
                            child: Text(f.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      proj.defaultFontId = v;
                      controller.markDirty();
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: proj.sprites.any((sp) => sp.id == proj.playerSpriteId)
                      ? proj.playerSpriteId
                      : proj.sprites.first.id,
                  decoration: InputDecoration(labelText: s.t('player_sprite')),
                  items: proj.sprites
                      .map((sp) => DropdownMenuItem(
                          value: sp.id,
                          child: Text(sp.name, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      proj.playerSpriteId = v;
                      controller.markDirty();
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('psx_${proj.id}'),
                        initialValue: proj.playerStartX.toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Start X'),
                        onChanged: (v) {
                          proj.playerStartX = int.tryParse(v) ?? 2;
                          controller.markDirty();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('psy_${proj.id}'),
                        initialValue: proj.playerStartY.toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Start Y'),
                        onChanged: (v) {
                          proj.playerStartY = int.tryParse(v) ?? 2;
                          controller.markDirty();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('php_${proj.id}'),
                        initialValue: proj.playerMaxHp.toString(),
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.t('max_hp')),
                        onChanged: (v) {
                          proj.playerMaxHp = (int.tryParse(v) ?? 5).clamp(1, 12);
                          controller.markDirty();
                        },
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Text(s.t('hud_settings'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.t('show_hp')),
                  value: proj.hud.showHp,
                  onChanged: (v) {
                    proj.hud.showHp = v;
                    controller.markDirty();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.t('show_score')),
                  value: proj.hud.showScore,
                  onChanged: (v) {
                    proj.hud.showScore = v;
                    controller.markDirty();
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Global Variables & Flags
        Card(
          color: const Color(0xFF1C2138),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.t('variables'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFFD175B8),
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _addVariableDialog(context, proj),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(s.t('add_variable')),
                    ),
                  ],
                ),
                for (final v in proj.variables)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      v.isFlag ? Icons.flag : Icons.tag,
                      color: const Color(0xFFD175B8),
                      size: 18,
                    ),
                    title: Text(v.name),
                    subtitle: Text('Initial: ${v.initialValue}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 18, color: Colors.redAccent),
                      onPressed: () {
                        proj.variables.remove(v);
                        controller.markDirty();
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Saved Projects Switcher
        Card(
          color: const Color(0xFF1C2138),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.t('projects'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _createProjectDialog(context),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(s.t('new_project')),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final demo = DemoProjects.createStarterDemo();
                    demo.id = 'demo_${DateTime.now().millisecondsSinceEpoch}';
                    await controller.createAndOpenProject(demo);
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(s.t('demo_project')),
                ),
                const SizedBox(height: 8),
                for (final item in controller.projects)
                  ListTile(
                    dense: true,
                    selected: item.id == proj.id,
                    leading: Icon(
                      item.id == proj.id
                          ? Icons.folder_open
                          : Icons.videogame_asset,
                      color: item.id == proj.id
                          ? const Color(0xFF2CE8F5)
                          : Colors.white54,
                    ),
                    title: Text(item.name),
                    subtitle: Text(
                        '${item.resolutionWidth}×${item.resolutionHeight} • ${item.scenes.length} scenes'),
                    trailing: controller.projects.length > 1
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: Colors.redAccent),
                            onPressed: () => controller.deleteProject(item.id),
                          )
                        : null,
                    onTap: () => controller.openProject(item),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _exportHtml(BuildContext context, GameProject proj) async {
    await controller.saveCurrentProject();
    final file = await controller.storage.exportHtmlFile(proj);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${strings.t('export_success')} ${file.path}')),
    );
    await controller.storage.shareFile(file, subject: '${proj.name}.html');
  }

  Future<void> _exportJson(BuildContext context, GameProject proj) async {
    await controller.saveCurrentProject();
    final file = await controller.storage.exportJsonFile(proj);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${strings.t('export_success')} ${file.path}')),
    );
    await controller.storage.shareFile(file, subject: '${proj.name}.json');
  }

  Future<void> _importJson(BuildContext context) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null) return;
    try {
      final bytes = await picked.readAsBytes();
      final raw = utf8.decode(bytes);
      final imported = GameProject.fromJsonString(raw);
      imported.id = 'imp_${DateTime.now().millisecondsSinceEpoch}';
      await controller.createAndOpenProject(imported);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid JSON: $e')),
        );
      }
    }
  }

  Future<void> _addVariableDialog(BuildContext context, GameProject proj) async {
    String varName = '';
    int initVal = 0;
    bool isFlag = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Text(strings.t('add_variable')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Name (e.g. keys, hp_potion)'),
                onChanged: (v) => varName = v.trim(),
              ),
              TextField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Initial Value'),
                onChanged: (v) => initVal = int.tryParse(v) ?? 0,
              ),
              SwitchListTile(
                title: const Text('Flag (0 / 1)'),
                value: isFlag,
                onChanged: (v) => setD(() => isFlag = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(strings.t('cancel'))),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(strings.t('add'))),
          ],
        ),
      ),
    );
    if (ok == true && varName.isNotEmpty) {
      proj.variables.add(GameVariable(
        name: varName,
        initialValue: initVal,
        isFlag: isFlag,
      ));
      controller.markDirty();
    }
  }

  Future<void> _createProjectDialog(BuildContext context) async {
    String name = 'My Retro Game';
    int w = 256;
    int h = 144;
    SceneType genre = SceneType.topDown;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Text(strings.t('new_project')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                decoration: InputDecoration(labelText: strings.t('name')),
                onChanged: (v) => name = v,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: '${w}x$h',
                decoration: InputDecoration(labelText: strings.t('resolution')),
                items: const [
                  DropdownMenuItem(value: '256x144', child: Text('256 × 144')),
                  DropdownMenuItem(value: '320x180', child: Text('320 × 180')),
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
              const SizedBox(height: 8),
              DropdownButtonFormField<SceneType>(
                initialValue: genre,
                decoration: InputDecoration(labelText: strings.t('scene_type')),
                items: SceneType.values
                    .map((t) => DropdownMenuItem(
                        value: t, child: Text(strings.t('type_${t.name}'))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setD(() => genre = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(strings.t('cancel'))),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(strings.t('confirm'))),
          ],
        ),
      ),
    );
    if (ok == true) {
      final created = DemoProjects.createBlankProject(
        name: name.trim().isEmpty ? 'Untitled Game' : name.trim(),
        resolutionWidth: w,
        resolutionHeight: h,
        initialType: genre,
      );
      await controller.createAndOpenProject(created);
    }
  }
}
