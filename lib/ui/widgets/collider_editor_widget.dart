import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/collision_shape.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/ui/widgets/sprite_preview.dart';

/// Shared Godot-style CollisionShape2D editor for Player & Actor hitboxes:
/// - Toggle enabled
/// - Choose shape (Rect, Circle, Slope /, Slope \, Triangle △)
/// - Quick size presets (Small / Medium / 1 Tile / Large) + fine W/H & Offset X/Y sliders
/// - Live translucent cyan-blue hitbox preview overlaid directly on top of the Sprite!
class ColliderEditorWidget extends StatelessWidget {
  final EntityCollider collider;
  final int tileSize;
  final AppStrings strings;
  final SpriteAsset? sprite;
  final PixelImageCache? cache;
  final VoidCallback onChanged;

  const ColliderEditorWidget({
    super.key,
    required this.collider,
    required this.tileSize,
    required this.strings,
    required this.onChanged,
    this.sprite,
    this.cache,
  });

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final maxDim = (tileSize * 2.5).clamp(24.0, 48.0);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF111526),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2E3656)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.crop_free, size: 17, color: Color(0xFF4FC3F7)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.t('collider_title'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4FC3F7),
                  ),
                ),
              ),
              Switch(
                value: collider.enabled,
                onChanged: (v) {
                  collider.enabled = v;
                  onChanged();
                },
              ),
            ],
          ),
          if (collider.enabled) ...[
            const SizedBox(height: 6),
            // Live Sprite + CollisionShape2D preview
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0C14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF343D5E)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (sprite != null && cache != null)
                        SpriteFrameThumb(
                          sprite: sprite!,
                          cache: cache!,
                          size: 40,
                        ),
                      CustomPaint(
                        size: const Size(64, 64),
                        painter: _ColliderMiniPreviewPainter(
                          collider: collider,
                          tileSize: tileSize,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${collider.width.round()}×${collider.height.round()} px  (off: ${collider.offsetX.round()}, ${collider.offsetY.round()})',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF4FC3F7)),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          _QuickSizeBtn(
                            label: s.t('col_size_small'),
                            onTap: () {
                              collider.width = (tileSize * 0.5).clamp(4.0, 48.0);
                              collider.height = (tileSize * 0.5).clamp(4.0, 48.0);
                              collider.offsetX = 0;
                              collider.offsetY = (tileSize * 0.15).roundToDouble();
                              onChanged();
                            },
                          ),
                          _QuickSizeBtn(
                            label: s.t('col_size_medium'),
                            onTap: () {
                              collider.width = (tileSize * 0.75).clamp(4.0, 48.0);
                              collider.height = (tileSize * 0.75).clamp(4.0, 48.0);
                              collider.offsetX = 0;
                              collider.offsetY = 0;
                              onChanged();
                            },
                          ),
                          _QuickSizeBtn(
                            label: s.t('col_size_full'),
                            onTap: () {
                              collider.width = tileSize.toDouble();
                              collider.height = tileSize.toDouble();
                              collider.offsetX = 0;
                              collider.offsetY = 0;
                              onChanged();
                            },
                          ),
                          _QuickSizeBtn(
                            label: s.t('col_size_large'),
                            onTap: () {
                              collider.width = (tileSize * 1.4).clamp(4.0, 48.0);
                              collider.height = (tileSize * 1.4).clamp(4.0, 48.0);
                              collider.offsetX = 0;
                              collider.offsetY = 0;
                              onChanged();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Shape selector chips
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: CollisionShapeKind.values.map((k) {
                return ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(s.t('shape_${k.name}'),
                      style: const TextStyle(fontSize: 11)),
                  selected: collider.shape == k,
                  onSelected: (_) {
                    collider.shape = k;
                    onChanged();
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            _CompactSlider(
              label: 'W',
              value: collider.width.clamp(4.0, maxDim),
              min: 4.0,
              max: maxDim,
              onChanged: (v) {
                collider.width = v.roundToDouble();
                onChanged();
              },
            ),
            _CompactSlider(
              label: 'H',
              value: collider.height.clamp(4.0, maxDim),
              min: 4.0,
              max: maxDim,
              onChanged: (v) {
                collider.height = v.roundToDouble();
                onChanged();
              },
            ),
            _CompactSlider(
              label: 'X',
              value: collider.offsetX.clamp(-16.0, 16.0),
              min: -16.0,
              max: 16.0,
              onChanged: (v) {
                collider.offsetX = v.roundToDouble();
                onChanged();
              },
            ),
            _CompactSlider(
              label: 'Y',
              value: collider.offsetY.clamp(-16.0, 16.0),
              min: -16.0,
              max: 16.0,
              onChanged: (v) {
                collider.offsetY = v.roundToDouble();
                onChanged();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickSizeBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _QuickSizeBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF1D243C),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF3A4466)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
      ),
    );
  }
}

class _CompactSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  const _CompactSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Colors.white60)),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              ),
              child: Slider(
                value: value,
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '${value.round()}',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 10, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColliderMiniPreviewPainter extends CustomPainter {
  final EntityCollider collider;
  final int tileSize;

  _ColliderMiniPreviewPainter({required this.collider, required this.tileSize});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = 40.0 / tileSize.clamp(4, 64);
    final w = collider.width * scale;
    final h = collider.height * scale;
    final cx = size.width * 0.5 + collider.offsetX * scale;
    final cy = size.height * 0.5 + collider.offsetY * scale;
    final rect = Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);
    drawCollisionShape(
      canvas,
      rect,
      collider.shape,
      fillColor: const Color(0x5529B6F6),
      strokeColor: const Color(0xCC4FC3F7),
    );
  }

  @override
  bool shouldRepaint(covariant _ColliderMiniPreviewPainter old) => true;
}

/// Shared Godot-style soft translucent collision shape renderer used across
/// Scene Canvas, Scene Tree preview, and Collider Inspector!
void drawCollisionShape(
  Canvas canvas,
  Rect rect,
  CollisionShapeKind shape, {
  Color fillColor = const Color(0x3D29B6F6),
  Color strokeColor = const Color(0x994FC3F7),
  double strokeWidth = 1.2,
}) {
  final fill = Paint()..color = fillColor;
  final stroke = Paint()
    ..color = strokeColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth;

  switch (shape) {
    case CollisionShapeKind.rect:
      canvas.drawRect(rect, fill);
      canvas.drawRect(rect, stroke);
      break;
    case CollisionShapeKind.circle:
      final r = (rect.width < rect.height ? rect.width : rect.height) * 0.5;
      canvas.drawCircle(rect.center, r, fill);
      canvas.drawCircle(rect.center, r, stroke);
      break;
    case CollisionShapeKind.slopeLeft:
      final path = Path()
        ..moveTo(rect.left, rect.bottom)
        ..lineTo(rect.right, rect.top)
        ..lineTo(rect.right, rect.bottom)
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
      break;
    case CollisionShapeKind.slopeRight:
      final path = Path()
        ..moveTo(rect.left, rect.top)
        ..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.left, rect.bottom)
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
      break;
    case CollisionShapeKind.triangleUp:
      final path = Path()
        ..moveTo(rect.center.dx, rect.top)
        ..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.left, rect.bottom)
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
      break;
  }
}
