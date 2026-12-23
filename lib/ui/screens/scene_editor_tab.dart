import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/widgets/sprite_preview.dart';
import 'package:pocket_forge/ui/widgets/view_size_dialog.dart';

enum SceneEditTool { tile, collision, actor, trigger, camera, erase }

/// Mobile-first Scene, Multi-Layer Tilemap, Parallax BG, UI/HUD Layer,
/// Collision, Actor, Trigger, and Camera Editor.
class SceneEditorTab extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;
  final VoidCallback onJumpToEvents;
  final VoidCallback? onSceneDeleted;
  final SceneEditTool initialTool;

  const SceneEditorTab({
    super.key,
    required this.controller,
    required this.strings,
    required this.onJumpToEvents,
    this.onSceneDeleted,
    this.initialTool = SceneEditTool.tile,
  });

  @override
  State<SceneEditorTab> createState() => _SceneEditorTabState();
}

class _SceneEditorTabState extends State<SceneEditorTab> {
  late SceneEditTool _tool;
  int _selectedTile = 0;
  int _selectedCollision = CollisionType.solid;
  double _editorScale = 2.0;
  bool _panMode = false;
  bool _paletteOpen = false; // Contextual: only expands when user taps a tool!
  bool _snapshotTakenForDrag = false;

  @override
  void initState() {
    super.initState();
    _tool = widget.initialTool;
  }

  @override
  void didUpdateWidget(covariant SceneEditorTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTool != widget.initialTool) {
      _tool = widget.initialTool;
      _paletteOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final proj = widget.controller.project;
    final scene = widget.controller.currentScene;
    if (proj == null || scene == null) return const SizedBox.shrink();

    final tileset = proj.findTileset(scene.tilesetId);
    final activeLayer = widget.controller.currentLayer;

    return Column(
      children: [
        _buildSceneHeader(context, proj, scene, activeLayer, s),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: _buildMapCanvas(context, proj, scene, tileset),
              ),
              // Contextual floating tool strip + expandable palette at bottom
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_paletteOpen)
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 132),
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xF0161A2D),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF343D5E)),
                        ),
                        child: SingleChildScrollView(
                          child:
                              _buildToolPalette(context, proj, scene, tileset, s),
                        ),
                      ),
                    _buildToolSelector(s, compact: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSceneHeader(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    SceneLayer? activeLayer,
    AppStrings s,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: const Color(0xFF171B2E),
      child: Row(
        children: [
          // Per-Scene Genre quick-switcher chip
          PopupMenuButton<SceneType>(
            tooltip: s.t('scene_type'),
            color: const Color(0xFF1E243D),
            onSelected: (next) {
              widget.controller.pushUndoSnapshot();
              scene.sceneType = next;
              scene.mechanics = SceneMechanics.forSceneType(
                next,
                projectileSpriteId: scene.mechanics.projectileSpriteId,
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
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF232944),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF2CE8F5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    scene.sceneType.name,
                    style: const TextStyle(
                        color: Color(0xFF2CE8F5),
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                  const Icon(Icons.arrow_drop_down,
                      size: 15, color: Color(0xFF2CE8F5)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Active Layer selector button (opens Layer Manager modal!)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _showLayersModal(context, proj, scene, s),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF111526),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF343D5E)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.layers, size: 15, color: Color(0xFFFEE761)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        activeLayer?.name ?? s.t('layers'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ),
                    Text(
                      '(${scene.layers.length})',
                      style: const TextStyle(fontSize: 10, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              _panMode ? Icons.pan_tool : Icons.brush,
              size: 19,
              color: _panMode ? const Color(0xFFFEE761) : const Color(0xFF2CE8F5),
            ),
            tooltip: _panMode ? 'Pan/Zoom Map' : 'Paint/Place',
            onPressed: () => setState(() => _panMode = !_panMode),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out, size: 17),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () =>
                setState(() => _editorScale = (_editorScale - 0.5).clamp(1.0, 4.0)),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in, size: 17),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () =>
                setState(() => _editorScale = (_editorScale + 0.5).clamp(1.0, 4.0)),
          ),
          IconButton(
            icon: const Icon(Icons.tune, size: 19, color: Color(0xFFFEAE34)),
            tooltip: s.t('scene_settings'),
            onPressed: () => _showSceneSettingsModal(context, proj, scene, s),
          ),
        ],
      ),
    );
  }

  Widget _buildToolSelector(AppStrings s, {bool compact = false}) {
    final items = <(SceneEditTool, IconData, String)>[
      (SceneEditTool.tile, Icons.grid_on, s.t('tool_tile')),
      (SceneEditTool.collision, Icons.block, s.t('tool_collision')),
      (SceneEditTool.actor, Icons.person_pin_circle, s.t('tool_actor')),
      (SceneEditTool.trigger, Icons.bolt, s.t('tool_trigger')),
      (SceneEditTool.camera, Icons.videocam, s.t('tool_camera')),
      (SceneEditTool.erase, Icons.cleaning_services, s.t('tool_erase')),
    ];
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xEE141829),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF343D5E)),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: items.map((item) {
              final selected = _tool == item.$1 && !_panMode;
              return Padding(
                padding: const EdgeInsets.only(right: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => setState(() {
                    if (_tool == item.$1 && !_panMode) {
                      _paletteOpen = !_paletteOpen;
                    } else {
                      _tool = item.$1;
                      _panMode = false;
                      _paletteOpen = item.$1 != SceneEditTool.erase;
                    }
                  }),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF0077B6)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.$2,
                            size: 15,
                            color: selected ? Colors.white : Colors.white70),
                        if (selected) ...[
                          const SizedBox(width: 4),
                          Text(
                            item.$3,
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildMapCanvas(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    TilesetAsset? tileset,
  ) {
    final effectiveTs = scene.tileSize ?? proj.tileSize;
    final cellPx = effectiveTs * _editorScale;
    final mapW = scene.widthTiles * cellPx;
    final mapH = scene.heightTiles * cellPx;

    Widget paintedMap = GestureDetector(
      onTapDown: _panMode
          ? null
          : (d) {
              _snapshotTakenForDrag = false;
              _handleCanvasInteract(context, proj, scene, d.localPosition, cellPx,
                  isTap: true);
            },
      onPanStart: _panMode ? null : (_) => _snapshotTakenForDrag = false,
      onPanUpdate: _panMode
          ? null
          : (d) {
              if (_tool == SceneEditTool.tile ||
                  _tool == SceneEditTool.collision ||
                  _tool == SceneEditTool.erase) {
                _handleCanvasInteract(
                    context, proj, scene, d.localPosition, cellPx,
                    isTap: false);
              }
            },
      child: CustomPaint(
        size: Size(mapW, mapH),
        painter: _SceneEditorPainter(
          project: proj,
          scene: scene,
          tileset: tileset,
          cache: widget.controller.imageCache,
          cellSize: cellPx,
          showCollisions: _tool == SceneEditTool.collision,
          showCameraOverlay: _tool == SceneEditTool.camera,
          selectedActorId: widget.controller.selectedActorId,
          selectedTriggerId: widget.controller.selectedTriggerId,
        ),
      ),
    );

    return Container(
      color: const Color(0xFF0A0C14),
      child: InteractiveViewer(
        constrained: false,
        boundaryMargin: const EdgeInsets.all(double.infinity),
        minScale: 0.25,
        maxScale: 4.0,
        panEnabled: _panMode,
        scaleEnabled: _panMode,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: paintedMap,
        ),
      ),
    );
  }

  void _handleCanvasInteract(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    Offset pos,
    double cellPx, {
    required bool isTap,
  }) {
    final tx = (pos.dx / cellPx).floor();
    final ty = (pos.dy / cellPx).floor();
    if (tx < 0 || ty < 0 || tx >= scene.widthTiles || ty >= scene.heightTiles) {
      return;
    }

    final activeLayer = widget.controller.currentLayer;
    final paintLayerId = (activeLayer != null && activeLayer.isTileBased)
        ? activeLayer.id
        : scene.primaryTileLayer?.id;

    switch (_tool) {
      case SceneEditTool.tile:
        if (scene.tileAt(tx, ty, layerId: paintLayerId) != _selectedTile) {
          if (!_snapshotTakenForDrag) {
            widget.controller.pushUndoSnapshot();
            _snapshotTakenForDrag = true;
          }
          scene.setTile(tx, ty, _selectedTile, layerId: paintLayerId);
          widget.controller.markDirty();
        }
        break;

      case SceneEditTool.collision:
        if (scene.collisionAt(tx, ty) != _selectedCollision) {
          if (!_snapshotTakenForDrag) {
            widget.controller.pushUndoSnapshot();
            _snapshotTakenForDrag = true;
          }
          scene.setCollision(tx, ty, _selectedCollision);
          widget.controller.markDirty();
        }
        break;

      case SceneEditTool.actor:
        if (!isTap) return;
        for (final a in scene.actors) {
          if (a.x == tx && a.y == ty) {
            widget.controller.selectActor(a.id);
            _showActorInspector(context, proj, scene, a);
            return;
          }
        }
        widget.controller.pushUndoSnapshot();
        final newActor = GameActor(
          id: 'act_${DateTime.now().microsecondsSinceEpoch}',
          name: 'Actor ${scene.actors.length + 1}',
          spriteId: proj.sprites.length > 1
              ? proj.sprites[1].id
              : (proj.sprites.isNotEmpty ? proj.sprites.first.id : 'spr_hero'),
          x: tx,
          y: ty,
        );
        scene.actors.add(newActor);
        widget.controller.selectActor(newActor.id);
        widget.controller.markDirty();
        _showActorInspector(context, proj, scene, newActor);
        break;

      case SceneEditTool.trigger:
        if (!isTap) return;
        for (final t in scene.triggers) {
          if (tx >= t.x && tx < t.x + t.width && ty >= t.y && ty < t.y + t.height) {
            widget.controller.selectTrigger(t.id);
            _showTriggerInspector(context, scene, t);
            return;
          }
        }
        widget.controller.pushUndoSnapshot();
        final newTrig = GameTrigger(
          id: 'trig_${DateTime.now().microsecondsSinceEpoch}',
          name: 'Trigger ${scene.triggers.length + 1}',
          x: tx,
          y: ty,
        );
        scene.triggers.add(newTrig);
        widget.controller.selectTrigger(newTrig.id);
        widget.controller.markDirty();
        _showTriggerInspector(context, scene, newTrig);
        break;

      case SceneEditTool.camera:
        if (!isTap) return;
        widget.controller.pushUndoSnapshot();
        scene.camera.mode = CameraMode.fixedPoint;
        scene.camera.fixedX = tx + 0.5;
        scene.camera.fixedY = ty + 0.5;
        widget.controller.markDirty();
        break;

      case SceneEditTool.erase:
        if (!_snapshotTakenForDrag) {
          widget.controller.pushUndoSnapshot();
          _snapshotTakenForDrag = true;
        }
        scene.setTile(tx, ty, -1, layerId: paintLayerId);
        scene.setCollision(tx, ty, CollisionType.none);
        scene.actors.removeWhere((a) => a.x == tx && a.y == ty);
        scene.triggers.removeWhere((t) => t.x == tx && t.y == ty);
        widget.controller.markDirty();
        break;
    }
  }

  Widget _buildToolPalette(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    TilesetAsset? tileset,
    AppStrings s,
  ) {
    switch (_tool) {
      case SceneEditTool.tile:
        if (tileset == null) return const SizedBox.shrink();
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: List.generate(tileset.tileCount, (i) {
            final selected = _selectedTile == i;
            return InkWell(
              onTap: () => setState(() => _selectedTile = i),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF2CE8F5)
                        : const Color(0xFF343D5E),
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: TileThumb(
                  tileset: tileset,
                  cache: widget.controller.imageCache,
                  tileIndex: i,
                  size: 34,
                ),
              ),
            );
          }),
        );

      case SceneEditTool.collision:
        final cols = <(int, String, Color)>[
          (CollisionType.solid, s.t('col_solid'), const Color(0xFFE43B44)),
          (CollisionType.oneWay, s.t('col_oneway'), const Color(0xFFFEAE34)),
          (CollisionType.ladder, s.t('col_ladder'), const Color(0xFF2CE8F5)),
          (CollisionType.hazard, s.t('col_hazard'), const Color(0xFFB55088)),
          (CollisionType.none, s.t('col_none'), const Color(0xFF63C74D)),
        ];
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: cols.map((c) {
            return ChoiceChip(
              avatar: CircleAvatar(backgroundColor: c.$3, radius: 6),
              label: Text(c.$2, style: const TextStyle(fontSize: 12)),
              selected: _selectedCollision == c.$1,
              onSelected: (_) => setState(() => _selectedCollision = c.$1),
            );
          }).toList(),
        );

      case SceneEditTool.actor:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (scene.actors.isEmpty)
              const Text(
                'Chạm lên bản đồ để đặt Actor mới / Tap map to place Actor',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ...scene.actors.map((a) => ActionChip(
                  avatar: const Icon(Icons.person, size: 15),
                  label: Text('${a.name} (${a.x},${a.y})',
                      style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    widget.controller.selectActor(a.id);
                    _showActorInspector(context, proj, scene, a);
                  },
                )),
          ],
        );

      case SceneEditTool.trigger:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (scene.triggers.isEmpty)
              const Text(
                'Chạm lên bản đồ để đặt vùng Trigger / Tap map to place Trigger',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ...scene.triggers.map((t) => ActionChip(
                  avatar: const Icon(Icons.bolt, size: 15, color: Color(0xFFFEE761)),
                  label: Text('${t.name} (${t.x},${t.y})',
                      style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    widget.controller.selectTrigger(t.id);
                    _showTriggerInspector(context, scene, t);
                  },
                )),
          ],
        );

      case SceneEditTool.camera:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${s.t('camera_zoom')}: ${scene.camera.zoom.toStringAsFixed(2)}x',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFFEE761)),
                ),
                ActionChip(
                  avatar: const Icon(Icons.aspect_ratio,
                      size: 14, color: Color(0xFF2CE8F5)),
                  label: Text(
                    'View: ${proj.resolutionWidth}×${proj.resolutionHeight}',
                    style:
                        const TextStyle(fontSize: 11, color: Color(0xFF2CE8F5)),
                  ),
                  onPressed: () => showViewSizeDialog(
                    context: context,
                    controller: widget.controller,
                    strings: s,
                  ),
                ),
                ChoiceChip(
                  label: Text(s.t('cam_followPlayer'),
                      style: const TextStyle(fontSize: 11)),
                  selected: scene.camera.mode == CameraMode.followPlayer,
                  onSelected: (_) {
                    scene.camera.mode = CameraMode.followPlayer;
                    widget.controller.markDirty();
                  },
                ),
                ChoiceChip(
                  label: Text(s.t('cam_fixedPoint'),
                      style: const TextStyle(fontSize: 11)),
                  selected: scene.camera.mode == CameraMode.fixedPoint,
                  onSelected: (_) {
                    scene.camera.mode = CameraMode.fixedPoint;
                    widget.controller.markDirty();
                  },
                ),
              ],
            ),
            Slider(
              value: scene.camera.zoom.clamp(0.5, 3.0),
              min: 0.5,
              max: 3.0,
              divisions: 25,
              onChanged: (v) {
                scene.camera.zoom = double.parse(v.toStringAsFixed(2));
                widget.controller.markDirty();
              },
            ),
          ],
        );

      case SceneEditTool.erase:
        return const Text(
          'Chạm hoặc kéo trên bản đồ để xóa Tile trên Layer đang chọn, Va chạm, Actor hoặc Trigger.',
          style: TextStyle(color: Colors.white70, fontSize: 12),
        );
    }
  }

  /// Full Layer Manager Modal: Parallax BG, Tile layers, Entities, Foreground, UI/HUD Widgets!
  Future<void> _showLayersModal(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    AppStrings s,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scroll) => StatefulBuilder(
          builder: (ctx, setM) => ListView(
            controller: scroll,
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  const Icon(Icons.layers, color: Color(0xFFFEE761)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(s.t('layers'),
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  PopupMenuButton<SceneLayerType>(
                    color: const Color(0xFF1E243D),
                    onSelected: (type) {
                      widget.controller.pushUndoSnapshot();
                      final len = scene.widthTiles * scene.heightTiles;
                      final nl = SceneLayer(
                        id: 'layer_${DateTime.now().millisecondsSinceEpoch}',
                        name: '${s.t('layer_${type.name}')} ${scene.layers.length + 1}',
                        type: type,
                        parallaxX: type == SceneLayerType.parallaxBg
                            ? 0.35
                            : (type == SceneLayerType.ui ? 0.0 : 1.0),
                        parallaxY: type == SceneLayerType.parallaxBg
                            ? 0.35
                            : (type == SceneLayerType.ui ? 0.0 : 1.0),
                        repeatX: type == SceneLayerType.parallaxBg,
                        tiles: (type == SceneLayerType.tile ||
                                type == SceneLayerType.foreground)
                            ? List<int>.filled(len, -1)
                            : [],
                      );
                      setM(() => scene.layers.add(nl));
                      widget.controller.selectLayer(nl.id);
                      widget.controller.markDirty();
                    },
                    itemBuilder: (_) => SceneLayerType.values
                        .map((t) => PopupMenuItem(
                              value: t,
                              child: Text(s.t('layer_${t.name}')),
                            ))
                        .toList(),
                    child: Chip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(s.t('add_layer'), style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (int i = 0; i < scene.layers.length; i++)
                _buildLayerCard(ctx, proj, scene, i, s, setM),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLayerCard(
    BuildContext ctx,
    GameProject proj,
    GameScene scene,
    int index,
    AppStrings s,
    StateSetter setM,
  ) {
    final l = scene.layers[index];
    final isSelected = widget.controller.currentLayer?.id == l.id;

    return Card(
      color: isSelected ? const Color(0xFF232C4D) : const Color(0xFF1C2138),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isSelected ? const Color(0xFF2CE8F5) : const Color(0xFF2E3656),
          width: isSelected ? 1.8 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    l.visible ? Icons.visibility : Icons.visibility_off,
                    size: 18,
                    color: l.visible ? const Color(0xFF63C74D) : Colors.white38,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () {
                    setM(() => l.visible = !l.visible);
                    widget.controller.markDirty();
                  },
                ),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      widget.controller.selectLayer(l.id);
                      setM(() {});
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.name,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                          '${s.t('layer_${l.type.name}')} • Parallax ${l.parallaxX.toStringAsFixed(1)}x',
                          style: const TextStyle(fontSize: 11, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                ),
                if (index > 0)
                  IconButton(
                    icon: const Icon(Icons.arrow_upward, size: 16),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    onPressed: () {
                      setM(() {
                        final item = scene.layers.removeAt(index);
                        scene.layers.insert(index - 1, item);
                      });
                      widget.controller.markDirty();
                    },
                  ),
                if (index < scene.layers.length - 1)
                  IconButton(
                    icon: const Icon(Icons.arrow_downward, size: 16),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    onPressed: () {
                      setM(() {
                        final item = scene.layers.removeAt(index);
                        scene.layers.insert(index + 1, item);
                      });
                      widget.controller.markDirty();
                    },
                  ),
                if (l.type != SceneLayerType.entities && scene.layers.length > 2)
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        size: 17, color: Colors.redAccent),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    onPressed: () {
                      setM(() => scene.layers.removeAt(index));
                      widget.controller.markDirty();
                    },
                  ),
              ],
            ),

            // Parallax BG controls
            if (l.type == SceneLayerType.parallaxBg ||
                l.type == SceneLayerType.foreground) ...[
              const SizedBox(height: 6),
              Text('${s.t('parallax_x')}: ${l.parallaxX.toStringAsFixed(2)}x',
                  style: const TextStyle(fontSize: 11)),
              Slider(
                value: l.parallaxX.clamp(0.0, 2.0),
                min: 0.0,
                max: 2.0,
                divisions: 20,
                onChanged: (v) {
                  setM(() {
                    l.parallaxX = double.parse(v.toStringAsFixed(2));
                    l.parallaxY = l.parallaxX;
                  });
                  widget.controller.markDirty();
                },
              ),
            ],
            if (l.type == SceneLayerType.parallaxBg) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked =
                            await FilePicker.pickFile(type: FileType.image);
                        if (picked == null) return;
                        final bytes = await picked.readAsBytes();
                        final rel = await widget.controller.storage
                            .saveAssetFileToProject(
                          proj,
                          'backgrounds',
                          picked.name,
                          bytes,
                        );
                        l.pngBase64 = base64Encode(bytes);
                        l.assetPath = rel;
                        await widget.controller.refreshLayerImage(scene, l);
                        setM(() {});
                      },
                      icon: const Icon(Icons.image, size: 16),
                      label: Text(s.t('import_bg'),
                          style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text(s.t('repeat_x'), style: const TextStyle(fontSize: 11)),
                    selected: l.repeatX,
                    onSelected: (v) {
                      setM(() => l.repeatX = v);
                      widget.controller.markDirty();
                    },
                  ),
                ],
              ),
            ],

            // UI / HUD Layer Widgets Editor!
            if (l.type == SceneLayerType.ui) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(s.t('ui_widgets'),
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF2CE8F5))),
                  ),
                  PopupMenuButton<UiWidgetKind>(
                    color: const Color(0xFF1E243D),
                    onSelected: (kind) {
                      setM(() {
                        l.uiWidgets.add(UiHudWidget(
                          id: 'ui_${DateTime.now().microsecondsSinceEpoch}',
                          kind: kind,
                          label: kind == UiWidgetKind.label ? 'TEXT' : '★',
                          varName: proj.variables.isNotEmpty
                              ? proj.variables.first.name
                              : 'coins',
                          anchor: kind == UiWidgetKind.hpBar
                              ? UiAnchor.topLeft
                              : UiAnchor.topRight,
                          x: 6,
                          y: 4,
                        ));
                      });
                      widget.controller.markDirty();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: UiWidgetKind.hpBar, child: Text('HP Bar (Thanh Máu)')),
                      PopupMenuItem(value: UiWidgetKind.variableText, child: Text('Variable Counter (Biến/Điểm)')),
                      PopupMenuItem(value: UiWidgetKind.label, child: Text('Text Label (Nhãn chữ)')),
                      PopupMenuItem(value: UiWidgetKind.icon, child: Text('Sprite Icon')),
                    ],
                    child: Text(
                      s.t('add_ui_widget'),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF2CE8F5)),
                    ),
                  ),
                ],
              ),
              for (final w in l.uiWidgets)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${w.kind.name}: "${w.label}" (${w.anchor.name})'),
                  subtitle: w.kind == UiWidgetKind.variableText
                      ? Text('Var: ${w.varScope}:${w.varName}')
                      : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 16, color: Colors.redAccent),
                    onPressed: () {
                      setM(() => l.uiWidgets.remove(w));
                      widget.controller.markDirty();
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showActorInspector(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    GameActor actor,
  ) async {
    final s = widget.strings;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(s.t('actor_inspector'),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.controller.selectActor(actor.id);
                        widget.onJumpToEvents();
                      },
                      icon: const Icon(Icons.bolt, size: 16),
                      label: Text(s.t('edit_events')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: actor.name,
                  decoration: InputDecoration(labelText: s.t('name')),
                  onChanged: (v) {
                    actor.name = v;
                    widget.controller.markDirty();
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: proj.sprites.any((sp) => sp.id == actor.spriteId)
                      ? actor.spriteId
                      : proj.sprites.first.id,
                  decoration: InputDecoration(labelText: s.t('sprite')),
                  items: proj.sprites
                      .map((sp) => DropdownMenuItem(
                          value: sp.id,
                          child: Text(sp.name, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() => actor.spriteId = v);
                      widget.controller.markDirty();
                    }
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<ActorBehavior>(
                  isExpanded: true,
                  initialValue: actor.behavior,
                  decoration: InputDecoration(labelText: s.t('behavior')),
                  items: ActorBehavior.values
                      .map((b) => DropdownMenuItem(
                            value: b,
                            child: Text(s.t('beh_${b.name}'),
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() => actor.behavior = v);
                      widget.controller.markDirty();
                    }
                  },
                ),
                if (actor.behavior != ActorBehavior.none) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: actor.behaviorSpeed.round().toString(),
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: s.t('speed')),
                          onChanged: (v) {
                            actor.behaviorSpeed = double.tryParse(v) ?? 32;
                            widget.controller.markDirty();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          initialValue: actor.behaviorRange.toString(),
                          keyboardType: TextInputType.number,
                          decoration:
                              InputDecoration(labelText: s.t('range_tiles')),
                          onChanged: (v) {
                            actor.behaviorRange = int.tryParse(v) ?? 4;
                            widget.controller.markDirty();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                SwitchListTile(
                  dense: true,
                  title: Text(s.t('solid')),
                  value: actor.solid,
                  onChanged: (v) {
                    setModalState(() => actor.solid = v);
                    widget.controller.markDirty();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: Text(s.t('visible')),
                  value: actor.visible,
                  onChanged: (v) {
                    setModalState(() => actor.visible = v);
                    widget.controller.markDirty();
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: Text(s.t('is_enemy')),
                  value: actor.isEnemy,
                  onChanged: (v) {
                    setModalState(() => actor.isEnemy = v);
                    widget.controller.markDirty();
                  },
                ),
                if (actor.isEnemy)
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: actor.maxHp.toString(),
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: s.t('max_hp')),
                          onChanged: (v) {
                            actor.maxHp = int.tryParse(v) ?? 3;
                            widget.controller.markDirty();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          initialValue: actor.contactDamage.toString(),
                          keyboardType: TextInputType.number,
                          decoration:
                              InputDecoration(labelText: s.t('contact_damage')),
                          onChanged: (v) {
                            actor.contactDamage = int.tryParse(v) ?? 1;
                            widget.controller.markDirty();
                          },
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent),
                  onPressed: () {
                    widget.controller.pushUndoSnapshot();
                    scene.actors.removeWhere((a) => a.id == actor.id);
                    widget.controller.selectActor(null);
                    widget.controller.markDirty();
                    Navigator.of(ctx).pop();
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(s.t('delete')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showTriggerInspector(
    BuildContext context,
    GameScene scene,
    GameTrigger trig,
  ) async {
    final s = widget.strings;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(s.t('trigger_inspector'),
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      widget.controller.selectTrigger(trig.id);
                      widget.onJumpToEvents();
                    },
                    icon: const Icon(Icons.bolt, size: 16),
                    label: Text(s.t('edit_events')),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: trig.name,
                decoration: InputDecoration(labelText: s.t('name')),
                onChanged: (v) {
                  trig.name = v;
                  widget.controller.markDirty();
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: trig.width.toString(),
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: s.t('width_tiles')),
                      onChanged: (v) {
                        trig.width = (int.tryParse(v) ?? 1).clamp(1, 20);
                        widget.controller.markDirty();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      initialValue: trig.height.toString(),
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: s.t('height_tiles')),
                      onChanged: (v) {
                        trig.height = (int.tryParse(v) ?? 1).clamp(1, 20);
                        widget.controller.markDirty();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style:
                    OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                onPressed: () {
                  widget.controller.pushUndoSnapshot();
                  scene.triggers.removeWhere((t) => t.id == trig.id);
                  widget.controller.selectTrigger(null);
                  widget.controller.markDirty();
                  Navigator.of(ctx).pop();
                },
                icon: const Icon(Icons.delete_outline),
                label: Text(s.t('delete')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSceneSettingsModal(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    AppStrings s,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.82,
        maxChildSize: 0.95,
        builder: (_, scroll) => StatefulBuilder(
          builder: (ctx, setModalState) => ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Text(s.t('scene_settings'),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: scene.name,
                decoration: InputDecoration(labelText: s.t('scene_name')),
                onChanged: (v) {
                  scene.name = v;
                  widget.controller.markDirty();
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<SceneType>(
                isExpanded: true,
                initialValue: scene.sceneType,
                decoration: InputDecoration(labelText: s.t('scene_type')),
                items: SceneType.values
                    .map((st) => DropdownMenuItem(
                          value: st,
                          child: Text(s.t('type_${st.name}'),
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setModalState(() {
                    scene.sceneType = v;
                    scene.mechanics = SceneMechanics.forSceneType(
                      v,
                      projectileSpriteId: scene.mechanics.projectileSpriteId,
                    );
                  });
                  widget.controller.markDirty();
                },
              ),
              const SizedBox(height: 10),
              // Scene Map Size (Tiles / Pixels / Tile Size / Presets)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final ok = await showResizeSceneDialog(
                    context: ctx,
                    controller: widget.controller,
                    scene: scene,
                    strings: s,
                  );
                  if (ok) {
                    setModalState(() {});
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF111526),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF343D5E)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.photo_size_select_large,
                          size: 18, color: Color(0xFFFEE761)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('resize_scene'),
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white60),
                            ),
                            Text(
                              '${scene.widthTiles}×${scene.heightTiles} tiles (${scene.widthTiles * (scene.tileSize ?? proj.tileSize)}×${scene.heightTiles * (scene.tileSize ?? proj.tileSize)} px)',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFFEE761),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit, size: 17, color: Colors.white54),
                    ],
                  ),
                ),
              ),
              const Divider(height: 24),
              Text(s.t('camera_settings'),
                  style: const TextStyle(
                      color: Color(0xFFFEE761), fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              // View Size (Game Viewport / Camera Frame Resolution)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final ok = await showViewSizeDialog(
                    context: ctx,
                    controller: widget.controller,
                    strings: s,
                  );
                  if (ok) setModalState(() {});
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF111526),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF343D5E)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.aspect_ratio,
                          size: 18, color: Color(0xFF2CE8F5)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('view_size'),
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white60),
                            ),
                            Text(
                              '${proj.resolutionWidth} × ${proj.resolutionHeight} px',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2CE8F5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit, size: 17, color: Colors.white54),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<CameraMode>(
                isExpanded: true,
                initialValue: scene.camera.mode,
                decoration: InputDecoration(labelText: s.t('camera_mode')),
                items: CameraMode.values
                    .map((m) => DropdownMenuItem(
                          value: m,
                          child: Text(s.t('cam_${m.name}'),
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setModalState(() => scene.camera.mode = v);
                    widget.controller.markDirty();
                  }
                },
              ),
              const SizedBox(height: 8),
              Text('${s.t('camera_zoom')}: ${scene.camera.zoom.toStringAsFixed(2)}x'),
              Slider(
                value: scene.camera.zoom.clamp(0.5, 3.0),
                min: 0.5,
                max: 3.0,
                divisions: 25,
                onChanged: (v) {
                  setModalState(() =>
                      scene.camera.zoom = double.parse(v.toStringAsFixed(2)));
                  widget.controller.markDirty();
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text(s.t('clamp_bounds')),
                value: scene.camera.clampToBounds,
                onChanged: (v) {
                  setModalState(() => scene.camera.clampToBounds = v);
                  widget.controller.markDirty();
                },
              ),
              const Divider(height: 24),
              Text(s.t('mechanics_settings'),
                  style: const TextStyle(
                      color: Color(0xFF2CE8F5), fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('${s.t('gravity')}: ${scene.mechanics.gravity.round()}'),
              Slider(
                value: scene.mechanics.gravity.clamp(0, 900),
                min: 0,
                max: 900,
                divisions: 18,
                onChanged: (v) {
                  setModalState(() => scene.mechanics.gravity = v);
                  widget.controller.markDirty();
                },
              ),
              Text('${s.t('move_speed')}: ${scene.mechanics.moveSpeed.round()}'),
              Slider(
                value: scene.mechanics.moveSpeed.clamp(0, 180),
                min: 0,
                max: 180,
                divisions: 18,
                onChanged: (v) {
                  setModalState(() => scene.mechanics.moveSpeed = v);
                  widget.controller.markDirty();
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text(s.t('allow_attack')),
                value: scene.mechanics.allowAttack,
                onChanged: (v) {
                  setModalState(() => scene.mechanics.allowAttack = v);
                  widget.controller.markDirty();
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text(s.t('allow_tap_interact')),
                value: scene.mechanics.allowTapInteract,
                onChanged: (v) {
                  setModalState(() => scene.mechanics.allowTapInteract = v);
                  widget.controller.markDirty();
                },
              ),
              const Divider(height: 24),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  final deleted = await confirmAndDeleteScene(
                    context: ctx,
                    controller: widget.controller,
                    project: proj,
                    scene: scene,
                    strings: s,
                  );
                  if (deleted && ctx.mounted) {
                    Navigator.of(ctx).pop();
                    widget.onSceneDeleted?.call();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.t('scene_deleted'))),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.delete_outline),
                label: Text(s.t('delete_scene')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SceneEditorPainter extends CustomPainter {
  final GameProject project;
  final GameScene scene;
  final TilesetAsset? tileset;
  final PixelImageCache cache;
  final double cellSize;
  final bool showCollisions;
  final bool showCameraOverlay;
  final String? selectedActorId;
  final String? selectedTriggerId;

  _SceneEditorPainter({
    required this.project,
    required this.scene,
    required this.tileset,
    required this.cache,
    required this.cellSize,
    required this.showCollisions,
    required this.showCameraOverlay,
    required this.selectedActorId,
    required this.selectedTriggerId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgColor =
        RetroPalette.colorAt(project.palette, scene.backgroundColorIndex);
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    final pixelPaint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;

    final tsImg = tileset != null ? cache.tilesetImage(tileset!.id) : null;

    // Render all visible Scene Layers in exact draw order
    for (final l in scene.layers) {
      if (!l.visible) continue;
      final lp = Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..color = Colors.white.withValues(alpha: l.opacity);

      if (l.type == SceneLayerType.parallaxBg) {
        final img = cache.layerImage(scene.id, l.id) ?? cache.backgroundImage(scene.id);
        if (img != null) {
          canvas.drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Offset.zero & size,
            lp,
          );
        }
      } else if (l.isTileBased && tileset != null && tsImg != null) {
        final cols = tileset!.columns;
        final srcSz = tileset!.tileSize.toDouble();
        for (int y = 0; y < scene.heightTiles; y++) {
          for (int x = 0; x < scene.widthTiles; x++) {
            final ti = l.tileAt(x, y, scene.widthTiles, scene.heightTiles);
            if (ti < 0) continue;
            canvas.drawImageRect(
              tsImg,
              Rect.fromLTWH((ti % cols) * srcSz, (ti ~/ cols) * srcSz, srcSz, srcSz),
              Rect.fromLTWH(x * cellSize, y * cellSize, cellSize, cellSize),
              lp,
            );
          }
        }
      } else if (l.type == SceneLayerType.entities) {
        _paintEntities(canvas, pixelPaint);
      }
    }

    // Subtle Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 0.6;
    for (int x = 0; x <= scene.widthTiles; x++) {
      canvas.drawLine(
          Offset(x * cellSize, 0), Offset(x * cellSize, size.height), gridPaint);
    }
    for (int y = 0; y <= scene.heightTiles; y++) {
      canvas.drawLine(
          Offset(0, y * cellSize), Offset(size.width, y * cellSize), gridPaint);
    }

    // Collision Overlay
    if (showCollisions) {
      for (int y = 0; y < scene.heightTiles; y++) {
        for (int x = 0; x < scene.widthTiles; x++) {
          final col = scene.collisionAt(x, y);
          if (col == CollisionType.none) continue;
          final color = switch (col) {
            CollisionType.solid => const Color(0x88E43B44),
            CollisionType.oneWay => const Color(0x88FEAE34),
            CollisionType.ladder => const Color(0x882CE8F5),
            CollisionType.hazard => const Color(0x88B55088),
            _ => Colors.transparent,
          };
          canvas.drawRect(
            Rect.fromLTWH(x * cellSize, y * cellSize, cellSize, cellSize),
            Paint()..color = color,
          );
        }
      }
    }

    // Triggers
    for (final t in scene.triggers) {
      final rect = Rect.fromLTWH(
        t.x * cellSize,
        t.y * cellSize,
        t.width * cellSize,
        t.height * cellSize,
      );
      final selected = t.id == selectedTriggerId;
      canvas.drawRect(rect, Paint()..color = const Color(0x55FEAE34));
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.5 : 1.5
          ..color = selected ? Colors.white : const Color(0xFFFEE761),
      );
    }

    // Camera Zoom & Viewport Preview Frame
    if (showCameraOverlay) {
      final scaleFactor = cellSize / project.tileSize;
      final viewW = (project.resolutionWidth / scene.camera.zoom) * scaleFactor;
      final viewH = (project.resolutionHeight / scene.camera.zoom) * scaleFactor;
      final cx = (scene.camera.mode == CameraMode.fixedPoint
              ? scene.camera.fixedX
              : project.playerStartX + 0.5) *
          cellSize;
      final cy = (scene.camera.mode == CameraMode.fixedPoint
              ? scene.camera.fixedY
              : project.playerStartY + 0.5) *
          cellSize;
      final camRect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: viewW,
        height: viewH,
      );
      canvas.drawRect(
        camRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xFFFEE761),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        5,
        Paint()..color = const Color(0xFFFEE761),
      );
    }
  }

  void _paintEntities(Canvas canvas, Paint pixelPaint) {
    if (project.startSceneId == scene.id) {
      final pRect = Rect.fromLTWH(
        project.playerStartX * cellSize,
        project.playerStartY * cellSize,
        cellSize,
        cellSize,
      );
      final heroSpr = project.findSprite(project.playerSpriteId);
      final heroImg = heroSpr != null ? cache.spriteImage(heroSpr.id) : null;
      if (heroSpr != null && heroImg != null) {
        canvas.drawImageRect(
          heroImg,
          Rect.fromLTWH(
              0, 0, heroSpr.frameWidth.toDouble(), heroSpr.frameHeight.toDouble()),
          pRect,
          pixelPaint,
        );
      }
      canvas.drawRect(
        pRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF63C74D),
      );
    }

    for (final a in scene.actors) {
      final rect =
          Rect.fromLTWH(a.x * cellSize, a.y * cellSize, cellSize, cellSize);
      final spr = project.findSprite(a.spriteId);
      final img = spr != null ? cache.spriteImage(spr.id) : null;
      if (spr != null && img != null) {
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, spr.frameWidth.toDouble(), spr.frameHeight.toDouble()),
          rect,
          pixelPaint,
        );
      }
      final selected = a.id == selectedActorId;
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.5 : 1.2
          ..color = selected
              ? const Color(0xFF2CE8F5)
              : (a.isEnemy ? const Color(0xFFFF0044) : Colors.white70),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SceneEditorPainter old) => true;
}
