import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/scene_preset.dart';
import 'package:pocket_forge/state/editor_controller.dart';

/// Unified Project Resolution & Tile Size dialog (accessible in Project Settings):
/// - Applies uniformly to the Project viewport AND all Scenes in the Project
/// - Supports Pixels or Tiles mode, configurable Tile Size (px), Landscape/Portrait swap
/// - Includes built-in presets, custom user presets, and Save Preset button
/// - Requires explicit confirmation when shrinking below the current resolution/size
///   because cropping can shift or remove sprites/objects outside the new bounds.
Future<bool> showProjectResolutionDialog({
  required BuildContext context,
  required EditorController controller,
  required AppStrings strings,
}) async {
  final proj = controller.project;
  if (proj == null) return false;

  final s = strings;
  int tileSize = proj.tileSize.clamp(4, 64);
  bool usePixels = true;
  final wCtrl = TextEditingController(text: '${proj.resolutionWidth}');
  final hCtrl = TextEditingController(text: '${proj.resolutionHeight}');
  final tsCtrl = TextEditingController(text: '$tileSize');

  int parsedTilePx() => (int.tryParse(tsCtrl.text.trim()) ?? tileSize).clamp(4, 64);

  int computedTilesW() {
    final ts = parsedTilePx();
    final raw = int.tryParse(wCtrl.text.trim()) ??
        (usePixels ? proj.resolutionWidth : (proj.resolutionWidth / ts).ceil());
    return usePixels ? (raw / ts).ceil().clamp(4, 120) : raw.clamp(4, 120);
  }

  int computedTilesH() {
    final ts = parsedTilePx();
    final raw = int.tryParse(hCtrl.text.trim()) ??
        (usePixels ? proj.resolutionHeight : (proj.resolutionHeight / ts).ceil());
    return usePixels ? (raw / ts).ceil().clamp(4, 120) : raw.clamp(4, 120);
  }

  int computedPxW() {
    final ts = parsedTilePx();
    return usePixels
        ? (int.tryParse(wCtrl.text.trim()) ?? proj.resolutionWidth).clamp(64, 1920)
        : (computedTilesW() * ts).clamp(64, 1920);
  }

  int computedPxH() {
    final ts = parsedTilePx();
    return usePixels
        ? (int.tryParse(hCtrl.text.trim()) ?? proj.resolutionHeight).clamp(64, 1920)
        : (computedTilesH() * ts).clamp(64, 1920);
  }

  final applied = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final ts = parsedTilePx();
        final tw = computedTilesW();
        final th = computedTilesH();
        final pxW = computedPxW();
        final pxH = computedPxH();
        final allPresets = [
          ...SceneSizePreset.builtins,
          ...controller.customPresets,
        ];

        void switchUnit(bool toPixels) {
          if (usePixels == toPixels) return;
          setD(() {
            usePixels = toPixels;
            wCtrl.text = toPixels ? '$pxW' : '$tw';
            hCtrl.text = toPixels ? '$pxH' : '$th';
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

        Future<void> saveCurrentAsPreset() async {
          String presetName = '';
          final ok = await showDialog<bool>(
            context: ctx,
            builder: (pCtx) => AlertDialog(
              backgroundColor: const Color(0xFF1A2036),
              title: Text(s.t('save_preset'), style: const TextStyle(fontSize: 15)),
              content: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  labelText: s.t('preset_name'),
                  hintText: 'e.g. Boss Arena',
                ),
                onChanged: (v) => presetName = v,
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(pCtx).pop(false),
                  child: Text(s.t('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(pCtx).pop(true),
                  child: Text(s.t('save')),
                ),
              ],
            ),
          );
          if (ok != true || presetName.trim().isEmpty) return;
          final rawW = usePixels ? pxW : tw;
          final rawH = usePixels ? pxH : th;
          final newPreset = SceneSizePreset(
            id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
            name: presetName.trim(),
            usePixels: usePixels,
            width: rawW,
            height: rawH,
            tileSize: ts,
          );
          await controller.saveCustomPreset(newPreset);
          if (ctx.mounted) setD(() {});
        }

        Future<void> handleConfirm() async {
          final nextPxW = computedPxW();
          final nextPxH = computedPxH();
          final nextTs = parsedTilePx();
          final nextTw = (nextPxW / nextTs).ceil().clamp(4, 120);
          final nextTh = (nextPxH / nextTs).ceil().clamp(4, 120);

          // Check if shrinking compared to original project size or any existing scene
          bool isShrinking =
              nextPxW < proj.resolutionWidth || nextPxH < proj.resolutionHeight;
          int affectedSprites = 0;
          for (final sc in proj.scenes) {
            if (nextTw < sc.widthTiles || nextTh < sc.heightTiles) {
              isShrinking = true;
            }
            for (final a in sc.actors) {
              if (a.x >= nextTw || a.y >= nextTh) affectedSprites++;
            }
            for (final t in sc.triggers) {
              if (t.x >= nextTw || t.y >= nextTh) affectedSprites++;
            }
          }

          if (isShrinking) {
            final details = affectedSprites > 0
                ? '\n\n• ${proj.resolutionWidth}×${proj.resolutionHeight} px → $nextPxW×$nextPxH px\n• $affectedSprites sprite / trigger nằm ngoài khung mới.'
                : '\n\n• ${proj.resolutionWidth}×${proj.resolutionHeight} px → $nextPxW×$nextPxH px';

            final confirmedShrink = await showDialog<bool>(
              context: ctx,
              builder: (wCtx) => AlertDialog(
                backgroundColor: const Color(0xFF1F1926),
                title: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Color(0xFFFEAE34)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t('shrink_confirm_title'),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                content: Text(
                  '${s.t('shrink_confirm_body')}$details',
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(wCtx).pop(false),
                    child: Text(s.t('cancel')),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                    ),
                    onPressed: () => Navigator.of(wCtx).pop(true),
                    icon: const Icon(Icons.compress, size: 17),
                    label: Text(s.t('confirm_shrink')),
                  ),
                ],
              ),
            );
            if (confirmedShrink != true) return;
          }

          controller.pushUndoSnapshot();
          proj.resolutionWidth = nextPxW;
          proj.resolutionHeight = nextPxH;
          proj.tileSize = nextTs;
          for (final sc in proj.scenes) {
            sc.tileSize = null;
            sc.resize(nextTw, nextTh);
          }
          controller.markDirty();
          if (ctx.mounted) Navigator.of(ctx).pop(true);
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF171B2E),
          title: Row(
            children: [
              const Icon(Icons.aspect_ratio, color: Color(0xFF2CE8F5), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t('project_resolution'),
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
                    s.t('project_resolution_hint'),
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(s.t('unit_pixels'),
                            style: const TextStyle(fontSize: 11)),
                        selected: usePixels,
                        onSelected: (_) => switchUnit(true),
                      ),
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(s.t('unit_tiles'),
                            style: const TextStyle(fontSize: 11)),
                        selected: !usePixels,
                        onSelected: (_) => switchUnit(false),
                      ),
                      SizedBox(
                        width: 68,
                        child: TextField(
                          controller: tsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Tile px',
                            isDense: true,
                          ),
                          onChanged: (_) => setD(() {}),
                        ),
                      ),
                      IconButton(
                        tooltip: s.t('swap_orientation'),
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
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
                      '$pxW × $pxH px  •  $tw × $th tiles (${ts}px)',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF2CE8F5)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.t('presets'),
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white70),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: saveCurrentAsPreset,
                        icon: const Icon(Icons.bookmark_add_outlined, size: 15),
                        label: Text(s.t('save_preset'),
                            style: const TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in allPresets)
                        InputChip(
                          backgroundColor:
                              (pxW == p.widthPixels && pxH == p.heightPixels)
                                  ? const Color(0xFF26466D)
                                  : const Color(0xFF1E243D),
                          side: BorderSide(
                            color: (pxW == p.widthPixels &&
                                    pxH == p.heightPixels)
                                ? const Color(0xFF2CE8F5)
                                : const Color(0xFF343D5E),
                          ),
                          label: Text(
                            '${p.name} (${p.widthPixels}×${p.heightPixels})',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () => applyPreset(p),
                          onDeleted: p.isBuiltin
                              ? null
                              : () async {
                                  await controller.deleteCustomPreset(p.id);
                                  if (ctx.mounted) setD(() {});
                                },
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
              onPressed: handleConfirm,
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
