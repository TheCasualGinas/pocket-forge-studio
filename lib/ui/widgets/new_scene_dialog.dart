import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/state/editor_controller.dart';

/// Streamlined popup dialog for creating a new Scene:
/// - Requires Scene Name
/// - Choose Genre (per-scene)
/// - Automatically inherits the Project's unified resolution & tile size
Future<GameScene?> showNewSceneDialog({
  required BuildContext context,
  required EditorController controller,
  required AppStrings strings,
  required double spawnWorldX,
  required double spawnWorldY,
}) async {
  final proj = controller.project;
  if (proj == null) return null;

  return showDialog<GameScene>(
    context: context,
    builder: (ctx) => _NewSceneDialog(
      project: proj,
      strings: strings,
      spawnWorldX: spawnWorldX,
      spawnWorldY: spawnWorldY,
    ),
  );
}

class _NewSceneDialog extends StatefulWidget {
  final GameProject project;
  final AppStrings strings;
  final double spawnWorldX;
  final double spawnWorldY;

  const _NewSceneDialog({
    required this.project,
    required this.strings,
    required this.spawnWorldX,
    required this.spawnWorldY,
  });

  @override
  State<_NewSceneDialog> createState() => _NewSceneDialogState();
}

class _NewSceneDialogState extends State<_NewSceneDialog> {
  late final TextEditingController _nameCtrl;
  SceneType _genre = SceneType.topDown;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: 'Scene ${widget.project.scenes.length + 1}',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = widget.strings.t('scene_name_required'));
      return;
    }

    final proj = widget.project;
    final ts = proj.tileSize.clamp(4, 64);
    final wTiles = (proj.resolutionWidth / ts).ceil().clamp(4, 120);
    final hTiles = (proj.resolutionHeight / ts).ceil().clamp(4, 120);

    final tilesetId =
        proj.tilesets.isNotEmpty ? proj.tilesets.first.id : 'ts_default';
    final scene = GameScene(
      id: 'scene_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      widthTiles: wTiles,
      heightTiles: hTiles,
      tileSize: null,
      tilesetId: tilesetId,
      tiles: List<int>.filled(wTiles * hTiles, -1),
      sceneType: _genre,
      worldX: widget.spawnWorldX,
      worldY: widget.spawnWorldY,
    );
    Navigator.of(context).pop(scene);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final proj = widget.project;
    final ts = proj.tileSize.clamp(4, 64);
    final wTiles = (proj.resolutionWidth / ts).ceil().clamp(4, 120);
    final hTiles = (proj.resolutionHeight / ts).ceil().clamp(4, 120);

    return AlertDialog(
      backgroundColor: const Color(0xFF171B2E),
      title: Row(
        children: [
          const Icon(Icons.add_box_outlined, color: Color(0xFF2CE8F5)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.t('new_scene_title'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Required Scene Name
              TextField(
                controller: _nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '${s.t('scene_name')} *',
                  errorText: _nameError,
                  isDense: true,
                ),
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
              ),
              const SizedBox(height: 12),

              // Genre selector
              DropdownButtonFormField<SceneType>(
                isExpanded: true,
                initialValue: _genre,
                decoration: InputDecoration(
                  labelText: s.t('scene_type'),
                  isDense: true,
                ),
                items: SceneType.values
                    .map((st) => DropdownMenuItem(
                          value: st,
                          child: Text(
                            s.t('type_${st.name}'),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _genre = v);
                },
              ),
              const SizedBox(height: 12),

              // Read-only Project Resolution chip
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF111526),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF2E3656)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.aspect_ratio,
                        size: 15, color: Color(0xFF2CE8F5)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${s.t('inherited_project_size')}: ${proj.resolutionWidth}×${proj.resolutionHeight} px ($wTiles×$hTiles tiles)',
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.t('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF2CE8F5),
            foregroundColor: const Color(0xFF0E101A),
          ),
          onPressed: _confirm,
          child: Text(s.t('confirm')),
        ),
      ],
    );
  }
}
