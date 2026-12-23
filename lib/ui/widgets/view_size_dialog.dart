import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/scene_preset.dart';
import 'package:pocket_forge/state/editor_controller.dart';

class _ViewPreset {
  final String label;
  final int width;
  final int height;
  const _ViewPreset(this.label, this.width, this.height);
}

const List<_ViewPreset> _builtInViewPresets = [
  _ViewPreset('Retro 16:9', 256, 144),
  _ViewPreset('HD Pixel', 320, 180),
  _ViewPreset('Wide HD', 480, 270),
  _ViewPreset('Game Boy', 160, 144),
  _ViewPreset('PICO-8', 128, 128),
  _ViewPreset('GBA 3:2', 240, 160),
  _ViewPreset('Portrait 9:16', 180, 320),
  _ViewPreset('Portrait Retro', 144, 256),
];

/// Popup dialog to change the game's View / Camera Viewport size (`resolutionWidth × resolutionHeight`)
/// in Pixels or Tiles, with built-in presets, Portrait/Landscape swap, and custom dimensions.
Future<bool> showViewSizeDialog({
  required BuildContext context,
  required EditorController controller,
  required AppStrings strings,
}) async {
  final proj = controller.project;
  if (proj == null) return false;

  final s = strings;
  final activeScene = controller.currentScene;
  final ts = (activeScene?.tileSize ?? proj.tileSize).clamp(4, 64);
  bool usePixels = true;
  bool syncSceneToView = activeScene != null &&
      activeScene.widthTiles * ts == proj.resolutionWidth &&
      activeScene.heightTiles * ts == proj.resolutionHeight;
  final wCtrl = TextEditingController(text: '${proj.resolutionWidth}');
  final hCtrl = TextEditingController(text: '${proj.resolutionHeight}');

  int parsedPxW() {
    final raw = int.tryParse(wCtrl.text.trim()) ?? proj.resolutionWidth;
    final px = usePixels ? raw : raw * ts;
    return px.clamp(64, 1920);
  }

  int parsedPxH() {
    final raw = int.tryParse(hCtrl.text.trim()) ?? proj.resolutionHeight;
    final px = usePixels ? raw : raw * ts;
    return px.clamp(64, 1920);
  }

  final applied = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final pxW = parsedPxW();
        final pxH = parsedPxH();
        final tilesW = (pxW / ts).toStringAsFixed(pxW % ts == 0 ? 0 : 1);
        final tilesH = (pxH / ts).toStringAsFixed(pxH % ts == 0 ? 0 : 1);

        void switchUnit(bool toPixels) {
          if (usePixels == toPixels) return;
          final curW = parsedPxW();
          final curH = parsedPxH();
          setD(() {
            usePixels = toPixels;
            wCtrl.text = toPixels
                ? '$curW'
                : '${(curW / ts).round().clamp(4, 120)}';
            hCtrl.text = toPixels
                ? '$curH'
                : '${(curH / ts).round().clamp(4, 120)}';
          });
        }

        void applyPreset(int w, int h) {
          setD(() {
            usePixels = true;
            wCtrl.text = '$w';
            hCtrl.text = '$h';
          });
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Row(
            children: [
              const Icon(Icons.aspect_ratio, color: Color(0xFF2CE8F5), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t('view_size'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('view_size_hint'),
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                  const SizedBox(height: 10),
                  // Unit toggle: Pixels vs Tiles + Swap W/H button
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text(s.t('unit_pixels'),
                            style: const TextStyle(fontSize: 11)),
                        selected: usePixels,
                        onSelected: (_) => switchUnit(true),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: Text(s.t('unit_tiles'),
                            style: const TextStyle(fontSize: 11)),
                        selected: !usePixels,
                        onSelected: (_) => switchUnit(false),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: s.t('swap_orientation'),
                        icon: const Icon(Icons.swap_horiz,
                            size: 20, color: Color(0xFFFEE761)),
                        onPressed: () {
                          final tmp = wCtrl.text;
                          setD(() {
                            wCtrl.text = hCtrl.text;
                            hCtrl.text = tmp;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: wCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: usePixels
                                ? s.t('width_px')
                                : s.t('width_tiles'),
                            isDense: true,
                          ),
                          onChanged: (_) => setD(() {}),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('×',
                            style:
                                TextStyle(fontSize: 16, color: Colors.white54)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: hCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: usePixels
                                ? s.t('height_px')
                                : s.t('height_tiles'),
                            isDense: true,
                          ),
                          onChanged: (_) => setD(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111526),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF2E3656)),
                    ),
                    child: Text(
                      '$pxW × $pxH px  •  $tilesW × $tilesH tiles (${ts}px)',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF2CE8F5)),
                    ),
                  ),
                  if (activeScene != null) ...[
                    const SizedBox(height: 4),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: syncSceneToView,
                      title: Text(
                        s.t('sync_scene_to_view'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onChanged: (v) => setD(() => syncSceneToView = v ?? false),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    s.t('presets'),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in _builtInViewPresets)
                        ActionChip(
                          backgroundColor: (pxW == p.width && pxH == p.height)
                              ? const Color(0xFF26466D)
                              : const Color(0xFF1E243D),
                          side: BorderSide(
                            color: (pxW == p.width && pxH == p.height)
                                ? const Color(0xFF2CE8F5)
                                : const Color(0xFF343D5E),
                          ),
                          label: Text(
                            '${p.label} (${p.width}×${p.height})',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () => applyPreset(p.width, p.height),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.t('cancel')),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2CE8F5),
                foregroundColor: const Color(0xFF0E101A),
              ),
              onPressed: () {
                controller.pushUndoSnapshot();
                final nextW = parsedPxW();
                final nextH = parsedPxH();
                proj.resolutionWidth = nextW;
                proj.resolutionHeight = nextH;
                if (syncSceneToView && activeScene != null) {
                  activeScene.resize(
                    (nextW / ts).ceil().clamp(4, 120),
                    (nextH / ts).ceil().clamp(4, 120),
                  );
                }
                controller.markDirty();
                Navigator.of(ctx).pop(true);
              },
              icon: const Icon(Icons.check, size: 18),
              label: Text(s.t('confirm')),
            ),
          ],
        );
      },
    ),
  );

  wCtrl.dispose();
  hCtrl.dispose();
  return applied == true;
}

/// Popup dialog to resize an existing Scene (Tiles or Pixels, custom Tile Size, and built-in/custom Presets).
Future<bool> showResizeSceneDialog({
  required BuildContext context,
  required EditorController controller,
  required GameScene scene,
  required AppStrings strings,
}) async {
  final proj = controller.project;
  if (proj == null) return false;

  final s = strings;
  int tileSize = scene.tileSize ?? proj.tileSize;
  bool usePixels = false;
  final wCtrl = TextEditingController(text: '${scene.widthTiles}');
  final hCtrl = TextEditingController(text: '${scene.heightTiles}');
  final tsCtrl = TextEditingController(text: '$tileSize');

  int parsedTilePx() => (int.tryParse(tsCtrl.text.trim()) ?? tileSize).clamp(4, 64);

  int computedTilesW() {
    final raw = int.tryParse(wCtrl.text.trim()) ?? scene.widthTiles;
    return usePixels
        ? (raw / parsedTilePx()).ceil().clamp(4, 120)
        : raw.clamp(4, 120);
  }

  int computedTilesH() {
    final raw = int.tryParse(hCtrl.text.trim()) ?? scene.heightTiles;
    return usePixels
        ? (raw / parsedTilePx()).ceil().clamp(4, 120)
        : raw.clamp(4, 120);
  }

  final applied = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final ts = parsedTilePx();
        final tw = computedTilesW();
        final th = computedTilesH();
        final allPresets = [
          ...SceneSizePreset.builtins,
          ...controller.customPresets,
        ];

        void switchUnit(bool toPixels) {
          if (usePixels == toPixels) return;
          setD(() {
            usePixels = toPixels;
            wCtrl.text = toPixels ? '${tw * ts}' : '$tw';
            hCtrl.text = toPixels ? '${th * ts}' : '$th';
          });
        }

        void applyPreset(SceneSizePreset p) {
          setD(() {
            usePixels = p.usePixels;
            tileSize = p.tileSize;
            tsCtrl.text = '${p.tileSize}';
            wCtrl.text = '${p.width}';
            hCtrl.text = '${p.height}';
          });
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Row(
            children: [
              const Icon(Icons.photo_size_select_large,
                  color: Color(0xFFFEE761), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${s.t('resize_scene')}: ${scene.name}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text(s.t('unit_tiles'),
                            style: const TextStyle(fontSize: 11)),
                        selected: !usePixels,
                        onSelected: (_) => switchUnit(false),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: Text(s.t('unit_pixels'),
                            style: const TextStyle(fontSize: 11)),
                        selected: usePixels,
                        onSelected: (_) => switchUnit(true),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: tsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Tile (px)',
                            isDense: true,
                          ),
                          onChanged: (_) => setD(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: wCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: usePixels
                                ? s.t('width_px')
                                : s.t('width_tiles'),
                            isDense: true,
                          ),
                          onChanged: (_) => setD(() {}),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('×',
                            style:
                                TextStyle(fontSize: 16, color: Colors.white54)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: hCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: usePixels
                                ? s.t('height_px')
                                : s.t('height_tiles'),
                            isDense: true,
                          ),
                          onChanged: (_) => setD(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111526),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF2E3656)),
                    ),
                    child: Text(
                      '$tw × $th tiles  =  ${tw * ts} × ${th * ts} px (${ts}px/tile)',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFFFEE761)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in allPresets)
                        ActionChip(
                          backgroundColor: const Color(0xFF1E243D),
                          label: Text(p.name, style: const TextStyle(fontSize: 11)),
                          onPressed: () => applyPreset(p),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.t('cancel')),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFEE761),
                foregroundColor: const Color(0xFF0E101A),
              ),
              onPressed: () {
                controller.pushUndoSnapshot();
                scene.tileSize = parsedTilePx();
                scene.resize(computedTilesW(), computedTilesH());
                controller.markDirty();
                Navigator.of(ctx).pop(true);
              },
              icon: const Icon(Icons.check, size: 18),
              label: Text(s.t('confirm')),
            ),
          ],
        );
      },
    ),
  );

  wCtrl.dispose();
  hCtrl.dispose();
  tsCtrl.dispose();
  return applied == true;
}

/// Confirms and deletes a Scene safely (supports Undo and works even when deleting the last Scene).
Future<bool> confirmAndDeleteScene({
  required BuildContext context,
  required EditorController controller,
  required GameProject project,
  required GameScene scene,
  required AppStrings strings,
}) async {
  final s = strings;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF171B2E),
      title: Row(
        children: [
          const Icon(Icons.delete_outline, color: Colors.redAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.t('delete_scene'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Text(
        '${s.t('delete_scene_confirm')} "${scene.name}"?',
        style: const TextStyle(fontSize: 13, color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(s.t('cancel')),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: () => Navigator.of(ctx).pop(true),
          icon: const Icon(Icons.delete, size: 17),
          label: Text(s.t('delete')),
        ),
      ],
    ),
  );

  if (confirmed != true) return false;

  controller.pushUndoSnapshot();
  project.scenes.removeWhere((x) => x.id == scene.id);
  if (project.startSceneId == scene.id) {
    project.startSceneId =
        project.scenes.isNotEmpty ? project.scenes.first.id : '';
  }
  controller.markDirty();
  return true;
}
