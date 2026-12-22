import 'dart:math';
import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/state/editor_controller.dart';

/// GB Studio-style infinite blank World Canvas where separate Scene cards float freely,
/// connected by automatic ChangeScene arrows. Drag to arrange scenes, switch genre per scene,
/// or tap any Scene card to enter Map / Object / Event Scripting mode!
class WorldCanvasTab extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;
  final void Function(GameScene scene, int initialMode) onOpenSceneDetail;

  const WorldCanvasTab({
    super.key,
    required this.controller,
    required this.strings,
    required this.onOpenSceneDetail,
  });

  @override
  State<WorldCanvasTab> createState() => _WorldCanvasTabState();
}

class _WorldCanvasTabState extends State<WorldCanvasTab> {
  static const double _canvasW = 2400;
  static const double _canvasH = 1600;
  static const double _cardW = 220;
  static const double _cardHeaderH = 38;
  static const double _cardPreviewH = 122;

  final TransformationController _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _addSceneOnCanvas(GameProject proj) {
    widget.controller.pushUndoSnapshot();
    final idx = proj.scenes.length;
    final last = proj.scenes.isNotEmpty ? proj.scenes.last : null;
    final newX = last != null ? (last.worldX + 270).clamp(40.0, _canvasW - 260) : 80.0;
    final newY = last != null ? last.worldY : 80.0;

    final sc = GameScene(
      id: 'scene_${DateTime.now().millisecondsSinceEpoch}',
      name: 'Scene ${idx + 1}',
      worldX: newX,
      worldY: newY,
      widthTiles: 20,
      heightTiles: 12,
      tilesetId: proj.tilesets.isNotEmpty ? proj.tilesets.first.id : 'ts_main',
      backgroundColorIndex: 1,
      sceneType: SceneType.topDown,
    );
    proj.scenes.add(sc);
    widget.controller.selectScene(sc.id);
    widget.controller.markDirty();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final proj = widget.controller.project;
    if (proj == null) return const SizedBox.shrink();

    return Stack(
      children: [
        // Infinite pannable & zoomable blank dot-grid World Canvas
        Container(
          color: const Color(0xFF0A0C14),
          child: InteractiveViewer(
            transformationController: _transform,
            constrained: false,
            boundaryMargin: const EdgeInsets.all(200),
            minScale: 0.35,
            maxScale: 2.0,
            child: SizedBox(
              width: _canvasW,
              height: _canvasH,
              child: Stack(
                children: [
                  // Background subtle dot grid + automatic GB Studio Scene connection arrows
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _WorldGridAndLinksPainter(
                        scenes: proj.scenes,
                        cardW: _cardW,
                        cardH: _cardHeaderH + _cardPreviewH + 38,
                      ),
                    ),
                  ),
                  // Floating draggable Scene cards
                  for (final sc in proj.scenes)
                    Positioned(
                      left: sc.worldX,
                      top: sc.worldY,
                      child: _buildSceneCard(context, proj, sc, s),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Top subtle hint pill
        Positioned(
          top: 8,
          left: 10,
          right: 10,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xDD141829),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF343D5E)),
                ),
                child: Text(
                  s.t('world_hint'),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),

        // Floating "+ Add Scene" button on the blank World Canvas
        Positioned(
          right: 14,
          bottom: 14,
          child: FloatingActionButton.extended(
            heroTag: 'world_add_scene',
            backgroundColor: const Color(0xFF2CE8F5),
            foregroundColor: const Color(0xFF0E101A),
            onPressed: () => _addSceneOnCanvas(proj),
            icon: const Icon(Icons.add),
            label: Text(
              s.t('add_scene'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSceneCard(
    BuildContext context,
    GameProject proj,
    GameScene sc,
    AppStrings s,
  ) {
    final isStart = proj.startSceneId == sc.id;
    final genreColor = _genreColor(sc.sceneType);

    return Container(
      width: _cardW,
      decoration: BoxDecoration(
        color: const Color(0xFF181D31),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isStart ? const Color(0xFF63C74D) : const Color(0xFF3A4466),
          width: isStart ? 2.2 : 1.5,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle header (drag card freely across World Canvas!)
          GestureDetector(
            onPanUpdate: (d) {
              setState(() {
                sc.worldX = (sc.worldX + d.delta.dx).clamp(16.0, _canvasW - _cardW - 16);
                sc.worldY = (sc.worldY + d.delta.dy).clamp(16.0, _canvasH - 220);
              });
              widget.controller.markDirty();
            },
            child: Container(
              height: _cardHeaderH,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF222844),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(10)),
              ),
              child: Row(
                children: [
                  Icon(
                    isStart ? Icons.flag : Icons.drag_indicator,
                    size: 16,
                    color: isStart ? const Color(0xFF63C74D) : Colors.white54,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      sc.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  // 1-tap Per-Scene Genre Switcher right on the World card!
                  PopupMenuButton<SceneType>(
                    tooltip: s.t('scene_type'),
                    padding: EdgeInsets.zero,
                    color: const Color(0xFF1E243D),
                    onSelected: (nextGenre) {
                      widget.controller.pushUndoSnapshot();
                      sc.sceneType = nextGenre;
                      sc.mechanics = SceneMechanics.forSceneType(
                        nextGenre,
                        projectileSpriteId: sc.mechanics.projectileSpriteId,
                      );
                      widget.controller.markDirty();
                    },
                    itemBuilder: (_) => SceneType.values
                        .map((st) => PopupMenuItem(
                              value: st,
                              child: Text(s.t('type_${st.name}'),
                                  style: const TextStyle(fontSize: 12)),
                            ))
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: genreColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: genreColor),
                      ),
                      child: Text(
                        _genreShort(sc.sceneType),
                        style: TextStyle(
                          color: genreColor,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Mini Scene Preview Canvas — tap to enter Scene Editor!
          InkWell(
            onTap: () {
              widget.controller.selectScene(sc.id);
              widget.onOpenSceneDetail(sc, 0);
            },
            child: SizedBox(
              width: _cardW,
              height: _cardPreviewH,
              child: CustomPaint(
                painter: _MiniScenePreviewPainter(
                  project: proj,
                  scene: sc,
                  cache: widget.controller.imageCache,
                ),
              ),
            ),
          ),

          // Quick-enter 3 Mode buttons right below preview: Map | Objects | Events
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: const BoxDecoration(
              color: Color(0xFF141829),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MiniModeBtn(
                    icon: Icons.layers,
                    label: 'Map',
                    color: const Color(0xFF2CE8F5),
                    onTap: () {
                      widget.controller.selectScene(sc.id);
                      widget.onOpenSceneDetail(sc, 0);
                    },
                  ),
                ),
                Expanded(
                  child: _MiniModeBtn(
                    icon: Icons.person_pin_circle,
                    label: 'Obj',
                    color: const Color(0xFF63C74D),
                    onTap: () {
                      widget.controller.selectScene(sc.id);
                      widget.onOpenSceneDetail(sc, 1);
                    },
                  ),
                ),
                Expanded(
                  child: _MiniModeBtn(
                    icon: Icons.bolt,
                    label: 'Event',
                    color: const Color(0xFFFEE761),
                    onTap: () {
                      widget.controller.selectScene(sc.id);
                      widget.onOpenSceneDetail(sc, 2);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _genreColor(SceneType t) => switch (t) {
        SceneType.topDown => const Color(0xFF63C74D),
        SceneType.platformer => const Color(0xFF2CE8F5),
        SceneType.adventure => const Color(0xFFE43B44),
        SceneType.pointAndClick => const Color(0xFFD175B8),
        SceneType.custom => const Color(0xFFFEAE34),
      };

  String _genreShort(SceneType t) => switch (t) {
        SceneType.topDown => 'RPG',
        SceneType.platformer => 'PLAT',
        SceneType.adventure => 'ACT',
        SceneType.pointAndClick => 'P&C',
        SceneType.custom => 'CUST',
      };
}

class _MiniModeBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MiniModeBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 2),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorldGridAndLinksPainter extends CustomPainter {
  final List<GameScene> scenes;
  final double cardW;
  final double cardH;

  _WorldGridAndLinksPainter({
    required this.scenes,
    required this.cardW,
    required this.cardH,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Dot grid background
    final dotPaint = Paint()..color = const Color(0xFF262D48);
    const step = 32.0;
    for (double y = step; y < size.height; y += step) {
      for (double x = step; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.3, dotPaint);
      }
    }

    // Draw curved connection arrows between scenes linked by ChangeScene events
    final byId = {for (final s in scenes) s.id: s};
    final linePaint = Paint()
      ..color = const Color(0xFF2CE8F5).withValues(alpha: 0.75)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    final arrowFill = Paint()..color = const Color(0xFF2CE8F5);

    for (final src in scenes) {
      final links = src.linkedSceneIds();
      for (final targetId in links) {
        final dst = byId[targetId];
        if (dst == null) continue;
        final p1 = Offset(src.worldX + cardW, src.worldY + cardH * 0.5);
        final p2 = Offset(dst.worldX, dst.worldY + cardH * 0.5);
        final dx = (p2.dx - p1.dx).abs() * 0.45 + 30;
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..cubicTo(p1.dx + dx, p1.dy, p2.dx - dx, p2.dy, p2.dx, p2.dy);
        canvas.drawPath(path, linePaint);

        // Arrowhead pointing into dst card
        const arrowSize = 8.0;
        final angle = atan2(p2.dy - p1.dy, (p2.dx - p1.dx).abs() < 1 ? 1 : p2.dx - p1.dx);
        final tip = p2;
        final a1 = tip - Offset(cos(angle - 0.5) * arrowSize, sin(angle - 0.5) * arrowSize);
        final a2 = tip - Offset(cos(angle + 0.5) * arrowSize, sin(angle + 0.5) * arrowSize);
        final head = Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(a1.dx, a1.dy)
          ..lineTo(a2.dx, a2.dy)
          ..close();
        canvas.drawPath(head, arrowFill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WorldGridAndLinksPainter old) => true;
}

class _MiniScenePreviewPainter extends CustomPainter {
  final GameProject project;
  final GameScene scene;
  final PixelImageCache cache;

  _MiniScenePreviewPainter({
    required this.project,
    required this.scene,
    required this.cache,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bg = RetroPalette.colorAt(project.palette, scene.backgroundColorIndex);
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    final cellW = size.width / scene.widthTiles;
    final cellH = size.height / scene.heightTiles;
    final cell = cellW < cellH ? cellW : cellH;
    final offX = (size.width - scene.widthTiles * cell) * 0.5;
    final offY = (size.height - scene.heightTiles * cell) * 0.5;

    final tileset = project.findTileset(scene.tilesetId);
    final tsImg = tileset != null ? cache.tilesetImage(tileset.id) : null;
    final pixelPaint = Paint()..filterQuality = FilterQuality.none;

    for (final l in scene.layers) {
      if (!l.visible) continue;
      if (l.isTileBased && tileset != null && tsImg != null) {
        final cols = tileset.columns;
        final srcSz = tileset.tileSize.toDouble();
        for (int y = 0; y < scene.heightTiles; y++) {
          for (int x = 0; x < scene.widthTiles; x++) {
            final ti = l.tileAt(x, y, scene.widthTiles, scene.heightTiles);
            if (ti < 0) continue;
            canvas.drawImageRect(
              tsImg,
              Rect.fromLTWH((ti % cols) * srcSz, (ti ~/ cols) * srcSz, srcSz, srcSz),
              Rect.fromLTWH(offX + x * cell, offY + y * cell, cell, cell),
              pixelPaint,
            );
          }
        }
      }
    }

    // Mini actor dots
    for (final a in scene.actors) {
      canvas.drawRect(
        Rect.fromLTWH(offX + a.x * cell, offY + a.y * cell, cell, cell),
        Paint()..color = a.isEnemy ? const Color(0xFFFF0044) : const Color(0xFFFEE761),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniScenePreviewPainter old) => true;
}
