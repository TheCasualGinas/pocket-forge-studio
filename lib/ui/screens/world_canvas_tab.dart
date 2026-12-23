import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/widgets/new_scene_dialog.dart';
import 'package:pocket_forge/ui/widgets/view_size_dialog.dart';

/// Truly infinite expandable World Canvas (no coordinate walls, smooth pinch-zoom 0.15x–3.0x):
/// - Scene name sits cleanly above each Scene card
/// - Long-press any Scene card to drag & reposition it anywhere on the infinite board
/// - Tap a Scene card to reveal a compact contextual action dock (Map | Object | Events | Genre | Delete)
/// - Tap empty space to dismiss the dock for a pure minimalist canvas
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
  static const double _cardW = 200;
  static const double _cardPreviewH = 114;
  static const double _labelH = 24;

  // Infinite camera state: screenPos = worldPos * _zoom + _pan
  Offset _pan = const Offset(24, 56);
  double _zoom = 0.85;

  // Gesture tracking for smooth 2-finger pinch-zoom + 1-finger pan
  Offset _startPan = Offset.zero;
  double _startZoom = 1.0;
  Offset _startFocal = Offset.zero;

  // Contextual selection & long-press scene drag state
  String? _selectedSceneId;
  String? _draggingSceneId;
  Offset _dragLastGlobal = Offset.zero;

  void _fitAllScenes(Size viewport, List<GameScene> scenes) {
    if (scenes.isEmpty || viewport.isEmpty) return;
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final s in scenes) {
      minX = min(minX, s.worldX);
      minY = min(minY, s.worldY);
      maxX = max(maxX, s.worldX + _cardW);
      maxY = max(maxY, s.worldY + _labelH + _cardPreviewH);
    }
    final contentW = (maxX - minX).clamp(180.0, 10000.0);
    final contentH = (maxY - minY).clamp(140.0, 10000.0);
    final pad = 48.0;
    final zx = (viewport.width - pad * 2) / contentW;
    final zy = (viewport.height - pad * 2) / contentH;
    final nextZoom = min(zx, zy).clamp(0.25, 1.35);
    final cx = (minX + maxX) * 0.5;
    final cy = (minY + maxY) * 0.5;
    setState(() {
      _zoom = nextZoom;
      _pan = Offset(
        viewport.width * 0.5 - cx * nextZoom,
        viewport.height * 0.5 - cy * nextZoom,
      );
    });
  }

  Future<void> _openCreateScenePopup(Size viewport, GameProject proj) async {
    // Spawn new scene centered in the currently visible viewport area
    final centerWorldX = ((viewport.width * 0.5 - _pan.dx) / _zoom) - _cardW * 0.5;
    final centerWorldY = ((viewport.height * 0.5 - _pan.dy) / _zoom) - _cardPreviewH * 0.5;

    final created = await showNewSceneDialog(
      context: context,
      controller: widget.controller,
      strings: widget.strings,
      spawnWorldX: centerWorldX,
      spawnWorldY: centerWorldY,
    );
    if (created == null) return;
    widget.controller.pushUndoSnapshot();
    proj.scenes.add(created);
    widget.controller.selectScene(created.id);
    widget.controller.markDirty();
    setState(() => _selectedSceneId = created.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final proj = widget.controller.project;
    if (proj == null) return const SizedBox.shrink();

    GameScene? selectedScene;
    if (_selectedSceneId != null) {
      for (final sc in proj.scenes) {
        if (sc.id == _selectedSceneId) selectedScene = sc;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Infinite pannable & pinch-zoomable canvas surface
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_selectedSceneId != null) {
                    setState(() => _selectedSceneId = null);
                  }
                },
                onScaleStart: (details) {
                  _startPan = _pan;
                  _startZoom = _zoom;
                  _startFocal = details.localFocalPoint;
                },
                onScaleUpdate: (details) {
                  final nextZoom = (_startZoom * details.scale).clamp(0.15, 3.0);
                  // Keep focal point anchored smoothly during pinch-zoom
                  final worldFocal = (_startFocal - _startPan) / _startZoom;
                  final nextPan = details.localFocalPoint - worldFocal * nextZoom;
                  setState(() {
                    _zoom = nextZoom;
                    _pan = nextPan;
                  });
                },
                child: CustomPaint(
                  size: viewport,
                  painter: _InfiniteWorldPainter(
                    scenes: proj.scenes,
                    pan: _pan,
                    zoom: _zoom,
                    cardW: _cardW,
                    cardH: _labelH + _cardPreviewH,
                  ),
                ),
              ),
            ),

            // Scene cards rendered in transformed screen space (true infinite coords!)
            for (final sc in proj.scenes) _buildPositionedSceneCard(proj, sc, s),

            // Friendly prompt if all scenes were deleted
            if (proj.scenes.isEmpty)
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xDD171B2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF343D5E)),
                  ),
                  child: Text(
                    s.t('no_scenes_hint'),
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ),
              ),

            // Minimalist subtle hint top-center (fades out once a scene is selected)
            if (selectedScene == null && proj.scenes.isNotEmpty)
              Positioned(
                top: 8,
                left: 16,
                right: 16,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xB8141829),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        s.t('long_press_move'),
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white60),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),

            // Compact zoom indicator + View Size pill (bottom-left)
            Positioned(
              left: 12,
              bottom: selectedScene != null ? 72 : 14,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _fitAllScenes(viewport, proj.scenes),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xDD171B2E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF343D5E)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.center_focus_strong,
                              size: 14, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text(
                            '${(_zoom * 100).round()}%',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => showViewSizeDialog(
                      context: context,
                      controller: widget.controller,
                      strings: s,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xDD171B2E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF343D5E)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.aspect_ratio,
                              size: 14, color: Color(0xFF2CE8F5)),
                          const SizedBox(width: 4),
                          Text(
                            '${proj.resolutionWidth}×${proj.resolutionHeight}',
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF2CE8F5)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Compact "+" button to open New Scene Popup (bottom-right)
            Positioned(
              right: 14,
              bottom: selectedScene != null ? 72 : 14,
              child: FloatingActionButton.small(
                heroTag: 'world_add_scene_btn',
                backgroundColor: const Color(0xFF2CE8F5),
                foregroundColor: const Color(0xFF0E101A),
                tooltip: s.t('add_scene'),
                onPressed: () => _openCreateScenePopup(viewport, proj),
                child: const Icon(Icons.add),
              ),
            ),

            // Contextual Scene Action Dock — ONLY shown when user taps a Scene!
            if (selectedScene != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: _buildContextualSceneDock(proj, selectedScene, s),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPositionedSceneCard(
    GameProject proj,
    GameScene sc,
    AppStrings s,
  ) {
    final screenX = sc.worldX * _zoom + _pan.dx;
    final screenY = sc.worldY * _zoom + _pan.dy;
    final isSelected = _selectedSceneId == sc.id;
    final isDragging = _draggingSceneId == sc.id;
    final isStart = proj.startSceneId == sc.id;
    final genreColor = _genreColor(sc.sceneType);

    return Positioned(
      left: screenX,
      top: screenY,
      child: Transform.scale(
        scale: _zoom,
        alignment: Alignment.topLeft,
        child: GestureDetector(
          onTap: () {
            ScaffoldMessenger.of(context).clearSnackBars();
            setState(() => _selectedSceneId = sc.id);
            widget.controller.selectScene(sc.id);
          },
          onDoubleTap: () {
            widget.controller.selectScene(sc.id);
            widget.onOpenSceneDetail(sc, 0);
          },
          // Long-press to drag/move Scene freely anywhere on the infinite canvas!
          onLongPressStart: (details) {
            HapticFeedback.mediumImpact();
            widget.controller.pushUndoSnapshot();
            setState(() {
              _draggingSceneId = sc.id;
              _selectedSceneId = sc.id;
              _dragLastGlobal = details.globalPosition;
            });
          },
          onLongPressMoveUpdate: (details) {
            if (_draggingSceneId != sc.id) return;
            final delta = details.globalPosition - _dragLastGlobal;
            _dragLastGlobal = details.globalPosition;
            setState(() {
              sc.worldX += delta.dx / _zoom;
              sc.worldY += delta.dy / _zoom;
            });
          },
          onLongPressEnd: (_) {
            if (_draggingSceneId == sc.id) {
              setState(() => _draggingSceneId = null);
              widget.controller.markDirty();
            }
          },
          child: SizedBox(
            width: _cardW,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Scene Name clearly displayed ON TOP of the Scene box!
                SizedBox(
                  height: _labelH,
                  child: Row(
                    children: [
                      if (isStart)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.flag,
                              size: 13, color: Color(0xFF63C74D)),
                        ),
                      Expanded(
                        child: Text(
                          sc.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDragging
                                ? const Color(0xFF2CE8F5)
                                : Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: genreColor.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: genreColor, width: 0.9),
                        ),
                        child: Text(
                          _genreShort(sc.sceneType),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: genreColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Minimalist Scene Map Preview Box
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: _cardW,
                  height: _cardPreviewH,
                  decoration: BoxDecoration(
                    color: const Color(0xFF15192B),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDragging
                          ? const Color(0xFF2CE8F5)
                          : (isSelected
                              ? const Color(0xFFFEE761)
                              : const Color(0xFF3A4466)),
                      width: isDragging ? 3 : (isSelected ? 2.2 : 1.4),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isDragging
                            ? const Color(0x662CE8F5)
                            : Colors.black54,
                        blurRadius: isDragging ? 14 : 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: CustomPaint(
                      painter: _MiniScenePreviewPainter(
                        project: proj,
                        scene: sc,
                        cache: widget.controller.imageCache,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContextualSceneDock(
    GameProject proj,
    GameScene sc,
    AppStrings s,
  ) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xF2171B2E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3A4466)),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DockActionBtn(
                icon: Icons.layers,
                label: 'Map',
                color: const Color(0xFF2CE8F5),
                onTap: () => widget.onOpenSceneDetail(sc, 0),
              ),
              _DockActionBtn(
                icon: Icons.person_pin_circle,
                label: 'Object',
                color: const Color(0xFF63C74D),
                onTap: () => widget.onOpenSceneDetail(sc, 1),
              ),
              _DockActionBtn(
                icon: Icons.bolt,
                label: 'Events',
                color: const Color(0xFFFEE761),
                onTap: () => widget.onOpenSceneDetail(sc, 2),
              ),
              _DockActionBtn(
                icon: Icons.photo_size_select_large,
                label: s.t('size_short'),
                color: const Color(0xFFFEAE34),
                onTap: () => showResizeSceneDialog(
                  context: context,
                  controller: widget.controller,
                  scene: sc,
                  strings: s,
                ),
              ),
              PopupMenuButton<SceneType>(
                tooltip: s.t('scene_type'),
                color: const Color(0xFF1E243D),
                onSelected: (next) {
                  widget.controller.pushUndoSnapshot();
                  sc.sceneType = next;
                  sc.mechanics = SceneMechanics.forSceneType(
                    next,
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sports_esports,
                          size: 17, color: Color(0xFFD175B8)),
                      const SizedBox(height: 2),
                      Text(
                        _genreShort(sc.sceneType),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD175B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _DockActionBtn(
                icon: Icons.delete_outline,
                label: s.t('delete'),
                color: Colors.redAccent,
                onTap: () async {
                  final deleted = await confirmAndDeleteScene(
                    context: context,
                    controller: widget.controller,
                    project: proj,
                    scene: sc,
                    strings: s,
                  );
                  if (deleted && mounted) {
                    setState(() => _selectedSceneId = null);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(milliseconds: 2500),
                        content: Text(s.t('scene_deleted')),
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () => widget.controller.undo(),
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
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

class _DockActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _DockActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfiniteWorldPainter extends CustomPainter {
  final List<GameScene> scenes;
  final Offset pan;
  final double zoom;
  final double cardW;
  final double cardH;

  _InfiniteWorldPainter({
    required this.scenes,
    required this.pan,
    required this.zoom,
    required this.cardW,
    required this.cardH,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Deep minimalist dark canvas background
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0A0C14));

    // Infinite adaptive dot grid rendered dynamically in screen space
    final rawStep = 36.0 * zoom;
    final step = rawStep < 14 ? rawStep * 2 : rawStep;
    final dotPaint = Paint()..color = const Color(0xFF232A45);
    final startX = pan.dx % step;
    final startY = pan.dy % step;

    for (double y = startY; y < size.height; y += step) {
      for (double x = startX; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.2, dotPaint);
      }
    }

    // Draw GB Studio-style connection arrows between linked Scenes in transformed coords
    final byId = {for (final s in scenes) s.id: s};
    final linePaint = Paint()
      ..color = const Color(0xFF2CE8F5).withValues(alpha: 0.7)
      ..strokeWidth = (2.2 * zoom).clamp(1.2, 3.5)
      ..style = PaintingStyle.stroke;
    final arrowFill = Paint()..color = const Color(0xFF2CE8F5);

    for (final src in scenes) {
      for (final targetId in src.linkedSceneIds()) {
        final dst = byId[targetId];
        if (dst == null) continue;
        final p1 = Offset(
          (src.worldX + cardW) * zoom + pan.dx,
          (src.worldY + cardH * 0.56) * zoom + pan.dy,
        );
        final p2 = Offset(
          dst.worldX * zoom + pan.dx,
          (dst.worldY + cardH * 0.56) * zoom + pan.dy,
        );
        final dx = (p2.dx - p1.dx).abs() * 0.45 + 24 * zoom;
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..cubicTo(p1.dx + dx, p1.dy, p2.dx - dx, p2.dy, p2.dx, p2.dy);
        canvas.drawPath(path, linePaint);

        final arrowSize = (7.5 * zoom).clamp(4.0, 11.0);
        final angle = atan2(p2.dy - p1.dy, (p2.dx - p1.dx).abs() < 1 ? 1 : p2.dx - p1.dx);
        final a1 = p2 - Offset(cos(angle - 0.5) * arrowSize, sin(angle - 0.5) * arrowSize);
        final a2 = p2 - Offset(cos(angle + 0.5) * arrowSize, sin(angle + 0.5) * arrowSize);
        canvas.drawPath(
          Path()
            ..moveTo(p2.dx, p2.dy)
            ..lineTo(a1.dx, a1.dy)
            ..lineTo(a2.dx, a2.dy)
            ..close(),
          arrowFill,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _InfiniteWorldPainter old) => true;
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
