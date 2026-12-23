import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/scene_preset.dart';
import 'package:pocket_forge/state/editor_controller.dart';

/// Popup dialog for creating a new Scene:
/// - Requires Scene Name
/// - Choose Genre (per-scene)
/// - Toggle size unit between Tiles and Pixels + customizable Tile Size (px)
/// - Select from built-in presets or save & reuse custom user presets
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
      controller: controller,
      project: proj,
      strings: strings,
      spawnWorldX: spawnWorldX,
      spawnWorldY: spawnWorldY,
    ),
  );
}

class _NewSceneDialog extends StatefulWidget {
  final EditorController controller;
  final GameProject project;
  final AppStrings strings;
  final double spawnWorldX;
  final double spawnWorldY;

  const _NewSceneDialog({
    required this.controller,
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
  late final TextEditingController _wCtrl;
  late final TextEditingController _hCtrl;
  late final TextEditingController _tilePxCtrl;

  bool _usePixels = false;
  int _tileSize = 16;
  SceneType _genre = SceneType.topDown;
  String? _nameError;
  String? _selectedPresetId;

  @override
  void initState() {
    super.initState();
    _tileSize = widget.project.tileSize;
    _nameCtrl = TextEditingController(
      text: 'Scene ${widget.project.scenes.length + 1}',
    );
    _wCtrl = TextEditingController(text: '20');
    _hCtrl = TextEditingController(text: '12');
    _tilePxCtrl = TextEditingController(text: '$_tileSize');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _wCtrl.dispose();
    _hCtrl.dispose();
    _tilePxCtrl.dispose();
    super.dispose();
  }

  int get _parsedW => (int.tryParse(_wCtrl.text) ?? (_usePixels ? 256 : 20)).clamp(1, 4096);
  int get _parsedH => (int.tryParse(_hCtrl.text) ?? (_usePixels ? 144 : 12)).clamp(1, 4096);
  int get _parsedTilePx => (int.tryParse(_tilePxCtrl.text) ?? _tileSize).clamp(4, 64);

  int get _computedWidthTiles => _usePixels
      ? (_parsedW / _parsedTilePx).ceil().clamp(4, 120)
      : _parsedW.clamp(4, 120);

  int get _computedHeightTiles => _usePixels
      ? (_parsedH / _parsedTilePx).ceil().clamp(4, 120)
      : _parsedH.clamp(4, 120);

  int get _computedWidthPx => _computedWidthTiles * _parsedTilePx;
  int get _computedHeightPx => _computedHeightTiles * _parsedTilePx;

  void _applyPreset(SceneSizePreset p) {
    setState(() {
      _selectedPresetId = p.id;
      _usePixels = p.usePixels;
      _tileSize = p.tileSize;
      _tilePxCtrl.text = '${p.tileSize}';
      _wCtrl.text = '${p.width}';
      _hCtrl.text = '${p.height}';
    });
  }

  void _switchUnit(bool toPixels) {
    if (_usePixels == toPixels) return;
    final ts = _parsedTilePx;
    final nextW = toPixels ? _computedWidthTiles * ts : _computedWidthTiles;
    final nextH = toPixels ? _computedHeightTiles * ts : _computedHeightTiles;
    setState(() {
      _usePixels = toPixels;
      _selectedPresetId = null;
      _wCtrl.text = '$nextW';
      _hCtrl.text = '$nextH';
    });
  }

  Future<void> _saveCurrentAsPreset() async {
    final s = widget.strings;
    String presetName = _usePixels
        ? '${_parsedW}x$_parsedH (${_parsedTilePx}px)'
        : '${_parsedW}x$_parsedH tiles (${_parsedTilePx}px)';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF171B2E),
        title: Text(s.t('save_preset'), style: const TextStyle(fontSize: 15)),
        content: TextFormField(
          initialValue: presetName,
          autofocus: true,
          decoration: InputDecoration(labelText: s.t('preset_name')),
          onChanged: (v) => presetName = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.t('save')),
          ),
        ],
      ),
    );
    if (ok != true || presetName.trim().isEmpty) return;

    final preset = SceneSizePreset(
      id: 'pre_custom_${DateTime.now().millisecondsSinceEpoch}',
      name: presetName.trim(),
      usePixels: _usePixels,
      width: _parsedW,
      height: _parsedH,
      tileSize: _parsedTilePx,
      isBuiltin: false,
    );
    await widget.controller.saveCustomPreset(preset);
    if (mounted) {
      setState(() => _selectedPresetId = preset.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${s.t('preset_saved')}: ${preset.name}'),
          duration: const Duration(milliseconds: 1200),
        ),
      );
    }
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = widget.strings.t('scene_name_required'));
      return;
    }

    final sc = GameScene(
      id: 'scene_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      worldX: widget.spawnWorldX,
      worldY: widget.spawnWorldY,
      widthTiles: _computedWidthTiles,
      heightTiles: _computedHeightTiles,
      tileSize: _parsedTilePx,
      tilesetId: widget.project.tilesets.isNotEmpty
          ? widget.project.tilesets.first.id
          : 'ts_main',
      backgroundColorIndex: 1,
      tiles: List<int>.filled(_computedWidthTiles * _computedHeightTiles, -1),
      collisions: List<int>.filled(_computedWidthTiles * _computedHeightTiles, 0),
      sceneType: _genre,
      mechanics: SceneMechanics.forSceneType(
        _genre,
        projectileSpriteId: 'spr_fireball',
      ),
    );
    Navigator.of(context).pop(sc);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final allPresets = [
      ...SceneSizePreset.builtins,
      ...widget.controller.customPresets,
    ];

    return AlertDialog(
      backgroundColor: const Color(0xFF171B2E),
      titlePadding: const EdgeInsets.fromLTRB(16, 14, 12, 4),
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      title: Row(
        children: [
          const Icon(Icons.add_box_outlined, color: Color(0xFF2CE8F5), size: 20),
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
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Required Scene Name
              TextField(
                controller: _nameCtrl,
                autofocus: false,
                decoration: InputDecoration(
                  labelText: '${s.t('scene_name')} *',
                  errorText: _nameError,
                ),
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
              ),
              const SizedBox(height: 10),

              // Genre selector
              DropdownButtonFormField<SceneType>(
                isExpanded: true,
                initialValue: _genre,
                decoration: InputDecoration(labelText: s.t('scene_type')),
                items: SceneType.values
                    .map((st) => DropdownMenuItem(
                          value: st,
                          child: Text(s.t('type_${st.name}'),
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _genre = v);
                },
              ),
              const SizedBox(height: 12),

              // Size Unit Toggle: Tiles vs Pixels
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: Center(child: Text(s.t('unit_tiles'))),
                      selected: !_usePixels,
                      onSelected: (_) => _switchUnit(false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Center(child: Text(s.t('unit_pixels'))),
                      selected: _usePixels,
                      onSelected: (_) => _switchUnit(true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Width, Height, and Tile Pixel Size inputs
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _wCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: _usePixels
                            ? s.t('width_px')
                            : s.t('width_tiles'),
                      ),
                      onChanged: (_) => setState(() => _selectedPresetId = null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _hCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: _usePixels
                            ? s.t('height_px')
                            : s.t('height_tiles'),
                      ),
                      onChanged: (_) => setState(() => _selectedPresetId = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Tile Size (px) selector + quick chips (8, 16, 24, 32)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tilePxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: s.t('tile_px_size')),
                      onChanged: (_) => setState(() => _selectedPresetId = null),
                    ),
                  ),
                  const SizedBox(width: 6),
                  for (final px in [8, 16, 32])
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        label: Text('${px}px', style: const TextStyle(fontSize: 11)),
                        onPressed: () => setState(() {
                          _tileSize = px;
                          _tilePxCtrl.text = '$px';
                          _selectedPresetId = null;
                        }),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Live summary pill + Save Preset button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF101424),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF2E3656)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_computedWidthTiles}×$_computedHeightTiles tiles • ${_computedWidthPx}×${_computedHeightPx}px',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF2CE8F5)),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: _saveCurrentAsPreset,
                      icon: const Icon(Icons.bookmark_add_outlined,
                          size: 15, color: Color(0xFFFEE761)),
                      label: Text(
                        s.t('save_preset'),
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFFFEE761)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Built-in & Custom Saved Presets chips
              Text(
                s.t('presets'),
                style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: allPresets.map((p) {
                  final sel = _selectedPresetId == p.id;
                  if (p.isBuiltin) {
                    return ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${p.name} (${p.usePixels ? '${p.width}×${p.height}px' : '${p.width}×${p.height}t'})',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: sel,
                      onSelected: (_) => _applyPreset(p),
                    );
                  }
                  return InputChip(
                    visualDensity: VisualDensity.compact,
                    selected: sel,
                    label: Text(p.name, style: const TextStyle(fontSize: 11)),
                    onPressed: () => _applyPreset(p),
                    onDeleted: () async {
                      await widget.controller.deleteCustomPreset(p.id);
                      if (mounted) setState(() {});
                    },
                  );
                }).toList(),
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
          onPressed: _submit,
          child: Text(s.t('confirm')),
        ),
      ],
    );
  }
}
