import 'dart:convert';
import 'dart:math';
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
import 'package:pocket_forge/ui/widgets/collider_editor_widget.dart';
import 'package:pocket_forge/ui/widgets/player_inspector_sheet.dart';
import 'package:pocket_forge/ui/widgets/scene_tree_drawer.dart';
import 'package:pocket_forge/ui/widgets/sprite_preview.dart';
import 'package:pocket_forge/ui/widgets/view_size_dialog.dart';

/// Top-level Scene work mode (Photoshop + Godot style):
/// - [navigate]: Default when opening a Scene — select, drag & inspect Player/Actors/Triggers/Collisions/Camera
/// - [paint]: Dedicated Paint Mode — reveals loaded Tileset tray for drawing/erasing tiles on active layer
enum SceneWorkMode { navigate, paint }

enum _NavTool { select, addActor, addTrigger, collision, camera }

/// Godot + GB Studio inspired Scene Editor:
/// - Clean Select/Navigate mode (default) vs dedicated Paint mode (loaded Tileset tray)
/// - Collapsible Right-Side Scene Tree & Layer Drawer (all Layers + ★ Player + Actors + Triggers + Camera2D)
/// - Always-visible soft translucent Collisions (Rect custom W×H, Circle, Slope /, Slope \, Triangle △)
/// - No borders around Actors in Paint mode; crisp selection frame only in Navigate mode
/// - Special Player Actor with dedicated Player Inspector (Sprite, Animation, CollisionShape2D)
/// - Simplified 2-option Camera2D (Follow Player | Static X, Y)
class SceneEditorTab extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;
  final VoidCallback onJumpToEvents;
  final VoidCallback? onSceneDeleted;
  final SceneWorkMode workMode;

  const SceneEditorTab({
    super.key,
    required this.controller,
    required this.strings,
    required this.onJumpToEvents,
    this.onSceneDeleted,
    this.workMode = SceneWorkMode.navigate,
  });

  @override
  State<SceneEditorTab> createState() => _SceneEditorTabState();
}

class _SceneEditorTabState extends State<SceneEditorTab> {
  // Navigate mode state
  _NavTool _navTool = _NavTool.select;
  bool _navTrayOpen = false;
  bool _playerSelected = false;
  String? _selectedCollisionId;
  bool _draggingSelection = false;
  Offset _dragAnchorWorld = Offset.zero;

  // Collision placement settings (Godot shapes + custom W×H)
  CollisionShapeKind _colShape = CollisionShapeKind.rect;
  double _colW = 16.0;
  double _colH = 16.0;
  bool _colEraseMode = false;

  // Paint mode state
  int _selectedTile = 0;
  bool _paintErase = false;
  bool _tilesetTrayOpen = true;

  // Shared canvas & right-side drawer state
  double _editorScale = 2.0;
  bool _panMode = false;
  bool _layerDrawerOpen = false;
  bool _snapshotTakenForDrag = false;

  @override
  void initState() {
    super.initState();
    final ts = widget.controller.currentScene?.tileSize ??
        widget.controller.project?.tileSize ??
        16;
    _colW = ts.toDouble();
    _colH = ts.toDouble();
  }

  @override
  void didUpdateWidget(covariant SceneEditorTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workMode != widget.workMode) {
      _panMode = false;
      if (widget.workMode == SceneWorkMode.paint) {
        _tilesetTrayOpen = true;
      } else {
        _navTool = _NavTool.select;
        _navTrayOpen = false;
      }
    }
  }

  bool get _isPaintMode => widget.workMode == SceneWorkMode.paint;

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
        _buildCompactSubBar(context, proj, scene, activeLayer, s),
        Expanded(
          child: Stack(
            children: [
              // Main 2D Viewport Canvas
              Positioned.fill(
                child: _buildMapCanvas(context, proj, scene, tileset),
              ),

              // Floating Right-Edge Layer/Scene-Tree Pull Tab (available in BOTH modes!)
              if (!_layerDrawerOpen)
                Positioned(
                  right: 0,
                  top: 56,
                  child: GestureDetector(
                    onTap: () => setState(() => _layerDrawerOpen = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 10),
                      decoration: const BoxDecoration(
                        color: Color(0xEC171C30),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(10),
                          bottomLeft: Radius.circular(10),
                        ),
                        border: Border(
                          top: BorderSide(color: Color(0xFF3A4466)),
                          left: BorderSide(color: Color(0xFF3A4466)),
                          bottom: BorderSide(color: Color(0xFF3A4466)),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 8,
                            offset: Offset(-2, 2),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.layers,
                              size: 16, color: Color(0xFF2CE8F5)),
                          SizedBox(height: 3),
                          Icon(Icons.chevron_left,
                              size: 14, color: Colors.white60),
                        ],
                      ),
                    ),
                  ),
                ),

              // Floating Bottom Contextual Controls (Paint Mode vs Navigate Mode)
              Positioned(
                left: 8,
                right: _layerDrawerOpen ? 256 : 8,
                bottom: 8,
                child: _isPaintMode
                    ? _buildPaintBottomArea(context, proj, scene, tileset, s)
                    : _buildNavigateBottomArea(context, proj, scene, s),
              ),

              // Tap-outside scrim + Collapsible Right-Side Scene Tree Drawer
              if (_layerDrawerOpen) ...[
                Positioned.fill(
                  right: 248,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => setState(() => _layerDrawerOpen = false),
                    child: const ColoredBox(color: Color(0x22000000)),
                  ),
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: SceneTreeDrawer(
                    controller: widget.controller,
                    project: proj,
                    scene: scene,
                    strings: s,
                    playerSelected: _playerSelected,
                    selectedCollisionId: _selectedCollisionId,
                    onClose: () => setState(() => _layerDrawerOpen = false),
                    onSelectPlayer: () {
                      setState(() {
                        _playerSelected = true;
                        _selectedCollisionId = null;
                        _navTool = _NavTool.select;
                      });
                      widget.controller.selectActor(null);
                      widget.controller.selectTrigger(null);
                    },
                    onInspectPlayer: () {
                      setState(() => _layerDrawerOpen = false);
                      showPlayerInspectorSheet(
                        context: context,
                        controller: widget.controller,
                        project: proj,
                        scene: scene,
                        strings: s,
                      );
                    },
                    onSelectActor: (a) {
                      setState(() {
                        _playerSelected = false;
                        _selectedCollisionId = null;
                        _navTool = _NavTool.select;
                      });
                      widget.controller.selectActor(a.id);
                    },
                    onInspectActor: (a) {
                      setState(() => _layerDrawerOpen = false);
                      widget.controller.selectActor(a.id);
                      _showActorInspector(context, proj, scene, a);
                    },
                    onSelectTrigger: (t) {
                      setState(() {
                        _playerSelected = false;
                        _selectedCollisionId = null;
                        _navTool = _NavTool.select;
                      });
                      widget.controller.selectTrigger(t.id);
                    },
                    onInspectTrigger: (t) {
                      setState(() => _layerDrawerOpen = false);
                      widget.controller.selectTrigger(t.id);
                      _showTriggerInspector(context, scene, t);
                    },
                    onAddActorQuick: () {
                      setState(() => _layerDrawerOpen = false);
                      _createActorAt(
                        context,
                        proj,
                        scene,
                        (scene.widthTiles ~/ 2).clamp(0, scene.widthTiles - 1),
                        (scene.heightTiles ~/ 2).clamp(0, scene.heightTiles - 1),
                      );
                    },
                    onAddTriggerQuick: () {
                      setState(() => _layerDrawerOpen = false);
                      _createTriggerAt(
                        context,
                        scene,
                        (scene.widthTiles ~/ 2).clamp(0, scene.widthTiles - 1),
                        (scene.heightTiles ~/ 2).clamp(0, scene.heightTiles - 1),
                      );
                    },
                    onSelectCamera: () {
                      setState(() {
                        _layerDrawerOpen = false;
                        _navTool = _NavTool.camera;
                        _navTrayOpen = true;
                      });
                    },
                    onSelectCollisionTool: () {
                      setState(() {
                        _layerDrawerOpen = false;
                        _navTool = _NavTool.collision;
                        _navTrayOpen = true;
                      });
                    },
                    onEditLayer: (l) {
                      setState(() => _layerDrawerOpen = false);
                      if (l.type == SceneLayerType.parallaxBg) {
                        _showParallaxLayerEditor(context, scene, l, s);
                      } else if (l.type == SceneLayerType.ui) {
                        _showUiLayerEditor(context, proj, l, s);
                      }
                    },
                    onAddLayer: () => _showAddLayerDialog(context, scene, s),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactSubBar(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    SceneLayer? activeLayer,
    AppStrings s,
  ) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFF15192B),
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
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF202640),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF2CE8F5), width: 0.9),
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
                      size: 14, color: Color(0xFF2CE8F5)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Context status badge (Active Tile Layer in Paint Mode, or Quick Player/Selected badge in Navigate Mode)
          Expanded(
            child: _isPaintMode
                ? Text(
                    'Layer: ${activeLayer?.name ?? 'Ground'}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  )
                : _buildNavigateContextChip(context, proj, scene, s),
          ),

          // Pan toggle
          IconButton(
            icon: Icon(
              _panMode ? Icons.pan_tool : Icons.pan_tool_outlined,
              size: 17,
              color: _panMode ? const Color(0xFFFEE761) : Colors.white60,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            tooltip: s.t('tool_pan'),
            onPressed: () => setState(() => _panMode = !_panMode),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out, size: 17, color: Colors.white70),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => setState(
                () => _editorScale = (_editorScale - 0.5).clamp(1.0, 4.0)),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in, size: 17, color: Colors.white70),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => setState(
                () => _editorScale = (_editorScale + 0.5).clamp(1.0, 4.0)),
          ),
          IconButton(
            icon: const Icon(Icons.tune, size: 18, color: Color(0xFFFEAE34)),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            tooltip: s.t('scene_settings'),
            onPressed: () => _showSceneSettingsModal(context, proj, scene, s),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigateContextChip(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    AppStrings s,
  ) {
    if (_playerSelected) {
      return Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => showPlayerInspectorSheet(
            context: context,
            controller: widget.controller,
            project: proj,
            scene: scene,
            strings: s,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0x28FEE761),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFFEE761), width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, size: 13, color: Color(0xFFFEE761)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Player (${proj.playerStartX},${proj.playerStartY})',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFEE761)),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.edit, size: 12, color: Color(0xFFFEE761)),
              ],
            ),
          ),
        ),
      );
    }

    final selActorId = widget.controller.selectedActorId;
    if (selActorId != null) {
      for (final a in scene.actors) {
        if (a.id == selActorId) {
          return Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _showActorInspector(context, proj, scene, a),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x2463C74D),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF63C74D), width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person_pin_circle,
                        size: 13, color: Color(0xFF63C74D)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${a.name} (${a.x},${a.y})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF63C74D)),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.edit, size: 12, color: Color(0xFF63C74D)),
                  ],
                ),
              ),
            ),
          );
        }
      }
    }

    final selTrigId = widget.controller.selectedTriggerId;
    if (selTrigId != null) {
      for (final t in scene.triggers) {
        if (t.id == selTrigId) {
          return Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _showTriggerInspector(context, scene, t),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x24FEE761),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFFEE761), width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt, size: 13, color: Color(0xFFFEE761)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${t.name} (${t.x},${t.y})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFEE761)),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.edit, size: 12, color: Color(0xFFFEE761)),
                  ],
                ),
              ),
            ),
          );
        }
      }
    }

    return Text(
      s.t('tap_select_actor'),
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 10.5, color: Colors.white54),
    );
  }

  /// Dedicated Paint Mode bottom area: shows loaded Tileset automatically + Brush/Eraser strip!
  Widget _buildPaintBottomArea(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    TilesetAsset? tileset,
    AppStrings s,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_tilesetTrayOpen && tileset != null)
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 132),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xF0161A2D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF343D5E)),
            ),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(tileset.tileCount, (i) {
                  final selected = !_paintErase && _selectedTile == i;
                  return InkWell(
                    onTap: () => setState(() {
                      _selectedTile = i;
                      _paintErase = false;
                      _panMode = false;
                    }),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF2CE8F5)
                              : const Color(0xFF343D5E),
                          width: selected ? 2.4 : 1,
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
              ),
            ),
          ),

        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xEE141829),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF343D5E)),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BottomToolBtn(
                  icon: Icons.brush,
                  label: s.t('tool_brush'),
                  selected: !_paintErase && !_panMode,
                  color: const Color(0xFF2CE8F5),
                  onTap: () => setState(() {
                    _paintErase = false;
                    _panMode = false;
                    _tilesetTrayOpen = true;
                  }),
                ),
                const SizedBox(width: 4),
                _BottomToolBtn(
                  icon: Icons.cleaning_services,
                  label: s.t('tool_erase'),
                  selected: _paintErase && !_panMode,
                  color: const Color(0xFFFF7043),
                  onTap: () => setState(() {
                    _paintErase = true;
                    _panMode = false;
                  }),
                ),
                const SizedBox(width: 4),
                _BottomToolBtn(
                  icon: _tilesetTrayOpen
                      ? Icons.keyboard_arrow_down
                      : Icons.grid_on,
                  label: 'Tileset',
                  selected: _tilesetTrayOpen,
                  color: const Color(0xFFFEE761),
                  onTap: () =>
                      setState(() => _tilesetTrayOpen = !_tilesetTrayOpen),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Navigate / Select Mode bottom area: Select/Move, +Actor, +Trigger, Collision, Camera, Player!
  Widget _buildNavigateBottomArea(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    AppStrings s,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_navTrayOpen &&
            (_navTool == _NavTool.collision || _navTool == _NavTool.camera))
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 164),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xF2161A2D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF343D5E)),
            ),
            child: SingleChildScrollView(
              child: _navTool == _NavTool.collision
                  ? _buildCollisionTray(proj, scene, s)
                  : _buildCameraTray(scene, s),
            ),
          ),

        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xEE141829),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF343D5E)),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BottomToolBtn(
                    icon: Icons.near_me,
                    label: s.t('tool_select'),
                    selected: _navTool == _NavTool.select && !_panMode,
                    color: const Color(0xFF2CE8F5),
                    onTap: () => setState(() {
                      _navTool = _NavTool.select;
                      _panMode = false;
                      _navTrayOpen = false;
                    }),
                  ),
                  const SizedBox(width: 2),
                  _BottomToolBtn(
                    icon: Icons.star,
                    label: 'Player',
                    selected: _playerSelected,
                    color: const Color(0xFFFEE761),
                    onTap: () {
                      setState(() {
                        _playerSelected = true;
                        _selectedCollisionId = null;
                        _navTool = _NavTool.select;
                        _panMode = false;
                      });
                      widget.controller.selectActor(null);
                      widget.controller.selectTrigger(null);
                      showPlayerInspectorSheet(
                        context: context,
                        controller: widget.controller,
                        project: proj,
                        scene: scene,
                        strings: s,
                      );
                    },
                  ),
                  const SizedBox(width: 2),
                  _BottomToolBtn(
                    icon: Icons.person_add_alt_1,
                    label: 'Actor',
                    selected: _navTool == _NavTool.addActor && !_panMode,
                    color: const Color(0xFF63C74D),
                    onTap: () => setState(() {
                      _navTool = _NavTool.addActor;
                      _panMode = false;
                      _navTrayOpen = false;
                    }),
                  ),
                  const SizedBox(width: 2),
                  _BottomToolBtn(
                    icon: Icons.bolt,
                    label: 'Trigger',
                    selected: _navTool == _NavTool.addTrigger && !_panMode,
                    color: const Color(0xFFFEAE34),
                    onTap: () => setState(() {
                      _navTool = _NavTool.addTrigger;
                      _panMode = false;
                      _navTrayOpen = false;
                    }),
                  ),
                  const SizedBox(width: 2),
                  _BottomToolBtn(
                    icon: Icons.crop_free,
                    label: 'Collision',
                    selected: _navTool == _NavTool.collision && !_panMode,
                    color: const Color(0xFF4FC3F7),
                    onTap: () => setState(() {
                      if (_navTool == _NavTool.collision && !_panMode) {
                        _navTrayOpen = !_navTrayOpen;
                      } else {
                        _navTool = _NavTool.collision;
                        _panMode = false;
                        _navTrayOpen = true;
                      }
                    }),
                  ),
                  const SizedBox(width: 2),
                  _BottomToolBtn(
                    icon: Icons.videocam,
                    label: 'Camera',
                    selected: _navTool == _NavTool.camera && !_panMode,
                    color: const Color(0xFFD175B8),
                    onTap: () => setState(() {
                      if (_navTool == _NavTool.camera && !_panMode) {
                        _navTrayOpen = !_navTrayOpen;
                      } else {
                        _navTool = _NavTool.camera;
                        _panMode = false;
                        _navTrayOpen = true;
                      }
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Simplified Godot Collision Shape tray: Rect, Circle, Slope /, Slope \, Triangle △ + Custom W×H + Eraser!
  Widget _buildCollisionTray(GameProject proj, GameScene scene, AppStrings s) {
    final ts = (scene.tileSize ?? proj.tileSize).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 5,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final kind in CollisionShapeKind.values)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(s.t('shape_${kind.name}'),
                    style: const TextStyle(fontSize: 11)),
                selected: !_colEraseMode && _colShape == kind,
                onSelected: (_) => setState(() {
                  _colShape = kind;
                  _colEraseMode = false;
                }),
              ),
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.cleaning_services,
                  size: 13, color: Colors.redAccent),
              label:
                  Text(s.t('tool_erase'), style: const TextStyle(fontSize: 11)),
              selected: _colEraseMode,
              onSelected: (_) => setState(() => _colEraseMode = true),
            ),
          ],
        ),
        if (!_colEraseMode) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'W: ${_colW.round()}px',
                style: const TextStyle(fontSize: 11, color: Color(0xFF4FC3F7)),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2.5,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                  ),
                  child: Slider(
                    value: _colW.clamp(4.0, ts * 6),
                    min: 4.0,
                    max: ts * 6,
                    onChanged: (v) => setState(() => _colW = v.roundToDouble()),
                  ),
                ),
              ),
              Text(
                'H: ${_colH.round()}px',
                style: const TextStyle(fontSize: 11, color: Color(0xFF4FC3F7)),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2.5,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                  ),
                  child: Slider(
                    value: _colH.clamp(4.0, ts * 6),
                    min: 4.0,
                    max: ts * 6,
                    onChanged: (v) => setState(() => _colH = v.roundToDouble()),
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text('1 Tile (${ts.round()}×${ts.round()})',
                    style: const TextStyle(fontSize: 10)),
                onPressed: () => setState(() {
                  _colW = ts;
                  _colH = ts;
                }),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text('½ Tile (${(ts / 2).round()}px)',
                    style: const TextStyle(fontSize: 10)),
                onPressed: () => setState(() {
                  _colW = (ts / 2).roundToDouble().clamp(4.0, 64.0);
                  _colH = (ts / 2).roundToDouble().clamp(4.0, 64.0);
                }),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text('2×1 (${(ts * 2).round()}×${ts.round()})',
                    style: const TextStyle(fontSize: 10)),
                onPressed: () => setState(() {
                  _colW = ts * 2;
                  _colH = ts;
                }),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Simplified 2-option Camera2D tray: Follow Player OR Static at specific (X, Y)
  Widget _buildCameraTray(GameScene scene, AppStrings s) {
    final isStatic = scene.camera.mode == CameraMode.fixedPoint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(s.t('cam_followPlayer'),
                  style: const TextStyle(fontSize: 11)),
              selected: !isStatic,
              onSelected: (_) {
                widget.controller.pushUndoSnapshot();
                scene.camera.mode = CameraMode.followPlayer;
                widget.controller.markDirty();
              },
            ),
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(s.t('cam_static_xy'),
                  style: const TextStyle(fontSize: 11)),
              selected: isStatic,
              onSelected: (_) {
                widget.controller.pushUndoSnapshot();
                scene.camera.mode = CameraMode.fixedPoint;
                widget.controller.markDirty();
              },
            ),
          ],
        ),
        if (isStatic) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('cam_fx_${scene.id}_${scene.camera.fixedX}'),
                  initialValue: scene.camera.fixedX.toStringAsFixed(1),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Static X (tile)',
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v);
                    if (parsed != null) {
                      scene.camera.fixedX =
                          parsed.clamp(0.0, scene.widthTiles.toDouble());
                      widget.controller.markDirty();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  key: ValueKey('cam_fy_${scene.id}_${scene.camera.fixedY}'),
                  initialValue: scene.camera.fixedY.toStringAsFixed(1),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Static Y (tile)',
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v);
                    if (parsed != null) {
                      scene.camera.fixedY =
                          parsed.clamp(0.0, scene.heightTiles.toDouble());
                      widget.controller.markDirty();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              'Zoom: ${scene.camera.zoom.toStringAsFixed(2)}x',
              style: const TextStyle(fontSize: 11, color: Color(0xFFD175B8)),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                ),
                child: Slider(
                  value: scene.camera.zoom.clamp(0.5, 3.0),
                  min: 0.5,
                  max: 3.0,
                  divisions: 25,
                  onChanged: (v) {
                    scene.camera.zoom = double.parse(v.toStringAsFixed(2));
                    widget.controller.markDirty();
                  },
                ),
              ),
            ),
          ],
        ),
      ],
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
              _handleCanvasTap(
                  context, proj, scene, d.localPosition, cellPx, effectiveTs);
            },
      onPanStart: _panMode
          ? null
          : (d) {
              _snapshotTakenForDrag = false;
              _handleCanvasDragStart(
                  proj, scene, d.localPosition, cellPx, effectiveTs);
            },
      onPanUpdate: _panMode
          ? null
          : (d) {
              _handleCanvasDragUpdate(
                  proj, scene, d.localPosition, cellPx, effectiveTs);
            },
      onPanEnd: _panMode
          ? null
          : (_) {
              _draggingSelection = false;
              _snapshotTakenForDrag = false;
            },
      child: CustomPaint(
        size: Size(mapW, mapH),
        painter: _SceneEditorPainter(
          project: proj,
          scene: scene,
          tileset: tileset,
          cache: widget.controller.imageCache,
          cellSize: cellPx,
          isNavigateMode: !_isPaintMode,
          showCameraOverlay: !_isPaintMode && _navTool == _NavTool.camera,
          playerSelected: _playerSelected,
          selectedActorId: widget.controller.selectedActorId,
          selectedTriggerId: widget.controller.selectedTriggerId,
          selectedCollisionId: _selectedCollisionId,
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
          padding: const EdgeInsets.fromLTRB(32, 24, 56, 170),
          child: paintedMap,
        ),
      ),
    );
  }

  void _handleCanvasTap(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    Offset pos,
    double cellPx,
    int effectiveTs,
  ) {
    final tx = (pos.dx / cellPx).floor();
    final ty = (pos.dy / cellPx).floor();
    if (tx < 0 || ty < 0 || tx >= scene.widthTiles || ty >= scene.heightTiles) {
      return;
    }
    final worldPxX = (pos.dx / cellPx) * effectiveTs;
    final worldPxY = (pos.dy / cellPx) * effectiveTs;

    // 1. PAINT MODE: Paint or erase tile on active Tile layer
    if (_isPaintMode) {
      final activeLayer = widget.controller.currentLayer;
      final paintLayerId = (activeLayer != null && activeLayer.isTileBased)
          ? activeLayer.id
          : scene.primaryTileLayer?.id;
      final nextVal = _paintErase ? -1 : _selectedTile;
      if (scene.tileAt(tx, ty, layerId: paintLayerId) != nextVal) {
        widget.controller.pushUndoSnapshot();
        scene.setTile(tx, ty, nextVal, layerId: paintLayerId);
        widget.controller.markDirty();
      }
      return;
    }

    // 2. NAVIGATE MODE
    switch (_navTool) {
      case _NavTool.select:
        // Check special Player Actor first
        if (proj.playerStartX == tx && proj.playerStartY == ty) {
          if (_playerSelected) {
            showPlayerInspectorSheet(
              context: context,
              controller: widget.controller,
              project: proj,
              scene: scene,
              strings: widget.strings,
            );
          } else {
            setState(() {
              _playerSelected = true;
              _selectedCollisionId = null;
            });
            widget.controller.selectActor(null);
            widget.controller.selectTrigger(null);
          }
          return;
        }
        // Check Actors
        for (final a in scene.actors.reversed) {
          if (a.x == tx && a.y == ty) {
            final already = widget.controller.selectedActorId == a.id;
            setState(() {
              _playerSelected = false;
              _selectedCollisionId = null;
            });
            widget.controller.selectActor(a.id);
            if (already) {
              _showActorInspector(context, proj, scene, a);
            }
            return;
          }
        }
        // Check Triggers
        for (final t in scene.triggers.reversed) {
          if (tx >= t.x &&
              tx < t.x + t.width &&
              ty >= t.y &&
              ty < t.y + t.height) {
            final already = widget.controller.selectedTriggerId == t.id;
            setState(() {
              _playerSelected = false;
              _selectedCollisionId = null;
            });
            widget.controller.selectTrigger(t.id);
            if (already) {
              _showTriggerInspector(context, scene, t);
            }
            return;
          }
        }
        // Check custom CollisionShapes
        final hitCol = _hitTestCollisionZone(scene, worldPxX, worldPxY);
        if (hitCol != null) {
          final already = _selectedCollisionId == hitCol.id;
          setState(() {
            _playerSelected = false;
            _selectedCollisionId = hitCol.id;
          });
          widget.controller.selectActor(null);
          widget.controller.selectTrigger(null);
          if (already) {
            _showCollisionZoneInspector(context, proj, scene, hitCol);
          }
          return;
        }
        // Clicked empty space -> clear selection
        setState(() {
          _playerSelected = false;
          _selectedCollisionId = null;
        });
        widget.controller.selectActor(null);
        widget.controller.selectTrigger(null);
        break;

      case _NavTool.addActor:
        _createActorAt(context, proj, scene, tx, ty);
        setState(() => _navTool = _NavTool.select);
        break;

      case _NavTool.addTrigger:
        _createTriggerAt(context, scene, tx, ty);
        setState(() => _navTool = _NavTool.select);
        break;

      case _NavTool.collision:
        if (_colEraseMode) {
          widget.controller.pushUndoSnapshot();
          scene.setCollision(tx, ty, CollisionType.none);
          final hit = _hitTestCollisionZone(scene, worldPxX, worldPxY);
          if (hit != null) {
            scene.collisionShapes.removeWhere((z) => z.id == hit.id);
            if (_selectedCollisionId == hit.id) _selectedCollisionId = null;
          }
          widget.controller.markDirty();
          return;
        }
        // If tapping an existing custom shape, inspect/edit it!
        final existing = _hitTestCollisionZone(scene, worldPxX, worldPxY);
        if (existing != null) {
          setState(() => _selectedCollisionId = existing.id);
          _showCollisionZoneInspector(context, proj, scene, existing);
          return;
        }
        // Place new CollisionShape snapped cleanly to tile origin (or centered for half-tile)
        widget.controller.pushUndoSnapshot();
        final zone = SceneCollisionZone(
          id: 'col_${DateTime.now().microsecondsSinceEpoch}',
          shape: _colShape,
          x: tx * effectiveTs.toDouble(),
          y: ty * effectiveTs.toDouble(),
          width: _colW,
          height: _colH,
        );
        scene.collisionShapes.add(zone);
        setState(() => _selectedCollisionId = zone.id);
        widget.controller.markDirty();
        break;

      case _NavTool.camera:
        widget.controller.pushUndoSnapshot();
        scene.camera.mode = CameraMode.fixedPoint;
        scene.camera.fixedX = tx + 0.5;
        scene.camera.fixedY = ty + 0.5;
        widget.controller.markDirty();
        break;
    }
  }

  void _handleCanvasDragStart(
    GameProject proj,
    GameScene scene,
    Offset pos,
    double cellPx,
    int effectiveTs,
  ) {
    if (_isPaintMode) return;
    if (_navTool != _NavTool.select) return;
    final tx = (pos.dx / cellPx).floor();
    final ty = (pos.dy / cellPx).floor();
    final worldPxX = (pos.dx / cellPx) * effectiveTs;
    final worldPxY = (pos.dy / cellPx) * effectiveTs;

    if (proj.playerStartX == tx && proj.playerStartY == ty) {
      setState(() {
        _playerSelected = true;
        _selectedCollisionId = null;
        _draggingSelection = true;
      });
      widget.controller.selectActor(null);
      widget.controller.selectTrigger(null);
      return;
    }
    for (final a in scene.actors.reversed) {
      if (a.x == tx && a.y == ty) {
        setState(() {
          _playerSelected = false;
          _selectedCollisionId = null;
          _draggingSelection = true;
        });
        widget.controller.selectActor(a.id);
        return;
      }
    }
    for (final t in scene.triggers.reversed) {
      if (tx >= t.x &&
          tx < t.x + t.width &&
          ty >= t.y &&
          ty < t.y + t.height) {
        setState(() {
          _playerSelected = false;
          _selectedCollisionId = null;
          _draggingSelection = true;
        });
        widget.controller.selectTrigger(t.id);
        return;
      }
    }
    final hitCol = _hitTestCollisionZone(scene, worldPxX, worldPxY);
    if (hitCol != null) {
      setState(() {
        _playerSelected = false;
        _selectedCollisionId = hitCol.id;
        _draggingSelection = true;
        _dragAnchorWorld = Offset(worldPxX - hitCol.x, worldPxY - hitCol.y);
      });
      widget.controller.selectActor(null);
      widget.controller.selectTrigger(null);
    }
  }

  void _handleCanvasDragUpdate(
    GameProject proj,
    GameScene scene,
    Offset pos,
    double cellPx,
    int effectiveTs,
  ) {
    final tx = (pos.dx / cellPx).floor().clamp(0, scene.widthTiles - 1);
    final ty = (pos.dy / cellPx).floor().clamp(0, scene.heightTiles - 1);
    final worldPxX = (pos.dx / cellPx) * effectiveTs;
    final worldPxY = (pos.dy / cellPx) * effectiveTs;

    // Paint Mode drag-painting / erasing tiles
    if (_isPaintMode) {
      final activeLayer = widget.controller.currentLayer;
      final paintLayerId = (activeLayer != null && activeLayer.isTileBased)
          ? activeLayer.id
          : scene.primaryTileLayer?.id;
      final nextVal = _paintErase ? -1 : _selectedTile;
      if (scene.tileAt(tx, ty, layerId: paintLayerId) != nextVal) {
        if (!_snapshotTakenForDrag) {
          widget.controller.pushUndoSnapshot();
          _snapshotTakenForDrag = true;
        }
        scene.setTile(tx, ty, nextVal, layerId: paintLayerId);
        widget.controller.markDirty();
      }
      return;
    }

    // Collision Erase drag
    if (_navTool == _NavTool.collision && _colEraseMode) {
      if (!_snapshotTakenForDrag) {
        widget.controller.pushUndoSnapshot();
        _snapshotTakenForDrag = true;
      }
      scene.setCollision(tx, ty, CollisionType.none);
      final hit = _hitTestCollisionZone(scene, worldPxX, worldPxY);
      if (hit != null) {
        scene.collisionShapes.removeWhere((z) => z.id == hit.id);
      }
      widget.controller.markDirty();
      return;
    }

    // Select Mode: Photoshop/Godot-style direct dragging of Player, Actor, Trigger, or CollisionShape!
    if (_navTool == _NavTool.select && _draggingSelection) {
      if (_playerSelected) {
        if (proj.playerStartX != tx || proj.playerStartY != ty) {
          if (!_snapshotTakenForDrag) {
            widget.controller.pushUndoSnapshot();
            _snapshotTakenForDrag = true;
          }
          proj.playerStartX = tx;
          proj.playerStartY = ty;
          widget.controller.markDirty();
        }
        return;
      }
      final selActorId = widget.controller.selectedActorId;
      if (selActorId != null) {
        for (final a in scene.actors) {
          if (a.id == selActorId && (a.x != tx || a.y != ty)) {
            if (!_snapshotTakenForDrag) {
              widget.controller.pushUndoSnapshot();
              _snapshotTakenForDrag = true;
            }
            a.x = tx;
            a.y = ty;
            widget.controller.markDirty();
          }
        }
        return;
      }
      final selTrigId = widget.controller.selectedTriggerId;
      if (selTrigId != null) {
        for (final t in scene.triggers) {
          if (t.id == selTrigId && (t.x != tx || t.y != ty)) {
            if (!_snapshotTakenForDrag) {
              widget.controller.pushUndoSnapshot();
              _snapshotTakenForDrag = true;
            }
            t.x = tx;
            t.y = ty;
            widget.controller.markDirty();
          }
        }
        return;
      }
      if (_selectedCollisionId != null) {
        for (final z in scene.collisionShapes) {
          if (z.id == _selectedCollisionId) {
            if (!_snapshotTakenForDrag) {
              widget.controller.pushUndoSnapshot();
              _snapshotTakenForDrag = true;
            }
            final maxPxW = scene.widthTiles * effectiveTs.toDouble();
            final maxPxH = scene.heightTiles * effectiveTs.toDouble();
            z.x = ((worldPxX - _dragAnchorWorld.dx) / 2).round() * 2.0;
            z.y = ((worldPxY - _dragAnchorWorld.dy) / 2).round() * 2.0;
            z.x = z.x.clamp(0.0, max(0.0, maxPxW - z.width));
            z.y = z.y.clamp(0.0, max(0.0, maxPxH - z.height));
            widget.controller.markDirty();
          }
        }
      }
    }
  }

  SceneCollisionZone? _hitTestCollisionZone(
    GameScene scene,
    double wx,
    double wy,
  ) {
    for (final z in scene.collisionShapes.reversed) {
      if (wx >= z.x && wx <= z.x + z.width && wy >= z.y && wy <= z.y + z.height) {
        return z;
      }
    }
    return null;
  }

  void _createActorAt(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    int tx,
    int ty,
  ) {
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
    setState(() {
      _playerSelected = false;
      _selectedCollisionId = null;
    });
    widget.controller.selectActor(newActor.id);
    widget.controller.markDirty();
    _showActorInspector(context, proj, scene, newActor);
  }

  void _createTriggerAt(
    BuildContext context,
    GameScene scene,
    int tx,
    int ty,
  ) {
    widget.controller.pushUndoSnapshot();
    final newTrig = GameTrigger(
      id: 'trig_${DateTime.now().microsecondsSinceEpoch}',
      name: 'Trigger ${scene.triggers.length + 1}',
      x: tx,
      y: ty,
    );
    scene.triggers.add(newTrig);
    setState(() {
      _playerSelected = false;
      _selectedCollisionId = null;
    });
    widget.controller.selectTrigger(newTrig.id);
    widget.controller.markDirty();
    _showTriggerInspector(context, scene, newTrig);
  }

  Future<void> _showCollisionZoneInspector(
    BuildContext context,
    GameProject proj,
    GameScene scene,
    SceneCollisionZone zone,
  ) async {
    final s = widget.strings;
    final ts = (scene.tileSize ?? proj.tileSize).toDouble();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.crop_free, color: Color(0xFF4FC3F7)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.t('collider_title'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    '${zone.width.round()}×${zone.height.round()} px',
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFF4FC3F7)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: CollisionShapeKind.values.map((k) {
                  return ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(s.t('shape_${k.name}'),
                        style: const TextStyle(fontSize: 11)),
                    selected: zone.shape == k,
                    onSelected: (_) {
                      widget.controller.pushUndoSnapshot();
                      setM(() => zone.shape = k);
                      widget.controller.markDirty();
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('W: ${zone.width.round()}',
                      style: const TextStyle(fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: zone.width.clamp(4.0, ts * 8),
                      min: 4.0,
                      max: ts * 8,
                      onChanged: (v) {
                        setM(() => zone.width = v.roundToDouble());
                        widget.controller.markDirty();
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text('H: ${zone.height.round()}',
                      style: const TextStyle(fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: zone.height.clamp(4.0, ts * 8),
                      min: 4.0,
                      max: ts * 8,
                      onChanged: (v) {
                        setM(() => zone.height = v.roundToDouble());
                        widget.controller.markDirty();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                ),
                onPressed: () {
                  widget.controller.pushUndoSnapshot();
                  scene.collisionShapes.removeWhere((z) => z.id == zone.id);
                  setState(() => _selectedCollisionId = null);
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

  Future<void> _showAddLayerDialog(
    BuildContext context,
    GameScene scene,
    AppStrings s,
  ) async {
    final picked = await showDialog<SceneLayerType>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: const Color(0xFF171B2E),
        title: Text(s.t('add_layer')),
        children: [
          for (final t in [
            SceneLayerType.parallaxBg,
            SceneLayerType.tile,
            SceneLayerType.foreground,
            SceneLayerType.ui,
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(t),
              child: Text(s.t('layer_${t.name}')),
            ),
        ],
      ),
    );
    if (picked == null) return;
    widget.controller.pushUndoSnapshot();
    final newId = 'layer_${DateTime.now().millisecondsSinceEpoch}';
    final newLayer = switch (picked) {
      SceneLayerType.parallaxBg => SceneLayer(
          id: newId,
          name: 'Parallax BG ${scene.layers.length}',
          type: SceneLayerType.parallaxBg,
          parallaxX: 0.4,
          parallaxY: 0.2,
          repeatX: true,
        ),
      SceneLayerType.tile => SceneLayer(
          id: newId,
          name: 'Tile Layer ${scene.layers.length}',
          type: SceneLayerType.tile,
          tiles: List<int>.filled(scene.widthTiles * scene.heightTiles, -1),
        ),
      SceneLayerType.foreground => SceneLayer(
          id: newId,
          name: 'Foreground ${scene.layers.length}',
          type: SceneLayerType.foreground,
          tiles: List<int>.filled(scene.widthTiles * scene.heightTiles, -1),
        ),
      SceneLayerType.ui => SceneLayer(
          id: newId,
          name: 'UI / HUD',
          type: SceneLayerType.ui,
          uiWidgets: [
            UiHudWidget(
              id: 'ui_${DateTime.now().millisecondsSinceEpoch}',
              kind: UiWidgetKind.label,
              x: 8,
              y: 8,
              label: 'HUD',
            ),
          ],
        ),
      SceneLayerType.entities => SceneLayer(
          id: newId,
          name: 'Entities',
          type: SceneLayerType.entities,
        ),
    };
    if (picked == SceneLayerType.parallaxBg) {
      scene.layers.insert(0, newLayer);
    } else {
      scene.layers.add(newLayer);
    }
    widget.controller.selectLayer(newLayer.id);
    widget.controller.markDirty();
  }

  Future<void> _showParallaxLayerEditor(
    BuildContext context,
    GameScene scene,
    SceneLayer layer,
    AppStrings s,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(layer.name,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        final picked = await FilePicker.pickFile(
                          type: FileType.image,
                        );
                        if (picked == null) return;
                        final bytes = await picked.readAsBytes();
                        if (bytes.isEmpty) return;
                        setM(() => layer.pngBase64 = base64Encode(bytes));
                        await widget.controller.refreshLayerImage(scene, layer);
                      },
                      icon: const Icon(Icons.image),
                      label: Text(s.t('import_bg')),
                    ),
                  ),
                  if (layer.pngBase64 != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      onPressed: () async {
                        setM(() => layer.pngBase64 = null);
                        await widget.controller.refreshLayerImage(scene, layer);
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                  '${s.t('parallax_x')}: ${layer.parallaxX.toStringAsFixed(2)}'),
              Slider(
                value: layer.parallaxX.clamp(0.0, 1.5),
                min: 0.0,
                max: 1.5,
                divisions: 15,
                onChanged: (v) {
                  setM(() => layer.parallaxX = v);
                  widget.controller.markDirty();
                },
              ),
              Text(
                  '${s.t('parallax_y')}: ${layer.parallaxY.toStringAsFixed(2)}'),
              Slider(
                value: layer.parallaxY.clamp(0.0, 1.5),
                min: 0.0,
                max: 1.5,
                divisions: 15,
                onChanged: (v) {
                  setM(() => layer.parallaxY = v);
                  widget.controller.markDirty();
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text(s.t('repeat_x')),
                value: layer.repeatX,
                onChanged: (v) {
                  setM(() => layer.repeatX = v);
                  widget.controller.markDirty();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showUiLayerEditor(
    BuildContext context,
    GameProject proj,
    SceneLayer layer,
    AppStrings s,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171B2E),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        builder: (_, scroll) => StatefulBuilder(
          builder: (ctx, setM) => ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(s.t('ui_widgets'),
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      setM(() {
                        layer.uiWidgets.add(
                          UiHudWidget(
                            id: 'ui_${DateTime.now().millisecondsSinceEpoch}',
                            kind: UiWidgetKind.variableText,
                            x: 10,
                            y: (24 + layer.uiWidgets.length * 14).toDouble(),
                            label: 'SCORE: ',
                            varName: proj.variables.isNotEmpty
                                ? proj.variables.first.name
                                : 'coins',
                          ),
                        );
                      });
                      widget.controller.markDirty();
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(s.t('add')),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (int i = 0; i < layer.uiWidgets.length; i++)
                Card(
                  color: const Color(0xFF1F253E),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<UiWidgetKind>(
                                isExpanded: true,
                                initialValue: layer.uiWidgets[i].kind,
                                decoration:
                                    const InputDecoration(labelText: 'Type'),
                                items: UiWidgetKind.values
                                    .map((t) => DropdownMenuItem(
                                          value: t,
                                          child: Text(t.name,
                                              overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setM(() => layer.uiWidgets[i].kind = v);
                                    widget.controller.markDirty();
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.redAccent),
                              onPressed: () {
                                setM(() => layer.uiWidgets.removeAt(i));
                                widget.controller.markDirty();
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                initialValue: '${layer.uiWidgets[i].x.round()}',
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(labelText: 'X (px)'),
                                onChanged: (v) {
                                  layer.uiWidgets[i].x =
                                      double.tryParse(v) ?? 4.0;
                                  widget.controller.markDirty();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                initialValue: '${layer.uiWidgets[i].y.round()}',
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(labelText: 'Y (px)'),
                                onChanged: (v) {
                                  layer.uiWidgets[i].y =
                                      double.tryParse(v) ?? 4.0;
                                  widget.controller.markDirty();
                                },
                              ),
                            ),
                          ],
                        ),
                        if (layer.uiWidgets[i].kind !=
                            UiWidgetKind.hpBar) ...[
                          const SizedBox(height: 6),
                          TextFormField(
                            initialValue: layer.uiWidgets[i].label,
                            decoration: const InputDecoration(
                                labelText: 'Text / Prefix'),
                            onChanged: (v) {
                              layer.uiWidgets[i].label = v;
                              widget.controller.markDirty();
                            },
                          ),
                        ],
                        if (layer.uiWidgets[i].kind ==
                            UiWidgetKind.variableText) ...[
                          const SizedBox(height: 6),
                          TextFormField(
                            initialValue: layer.uiWidgets[i].varName,
                            decoration: const InputDecoration(
                                labelText: 'Global Variable Name'),
                            onChanged: (v) {
                              layer.uiWidgets[i].varName = v;
                              widget.controller.markDirty();
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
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
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scroll) => StatefulBuilder(
          builder: (ctx, setModalState) {
            final actorSprite = proj.findSprite(actor.spriteId);
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    if (actorSprite != null) ...[
                      SpriteFrameThumb(
                        sprite: actorSprite,
                        cache: widget.controller.imageCache,
                        size: 32,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        '${s.t('actor_inspector')}: ${actor.name}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.onJumpToEvents();
                      },
                      icon: const Icon(Icons.bolt, size: 16),
                      label: Text(s.t('edit_events')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: actor.name,
                  decoration: InputDecoration(
                    labelText: s.t('name'),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    actor.name = v;
                    widget.controller.markDirty();
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue:
                      proj.sprites.any((sp) => sp.id == actor.spriteId)
                          ? actor.spriteId
                          : (proj.sprites.isNotEmpty
                              ? proj.sprites.first.id
                              : null),
                  decoration: InputDecoration(
                    labelText: s.t('sprite'),
                    isDense: true,
                  ),
                  items: proj.sprites
                      .map((sp) => DropdownMenuItem(
                            value: sp.id,
                            child:
                                Text(sp.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() => actor.spriteId = v);
                      widget.controller.markDirty();
                    }
                  },
                ),
                const SizedBox(height: 10),
                // Built-in Actor CollisionShape2D editor!
                ColliderEditorWidget(
                  collider: actor.collider,
                  tileSize: scene.tileSize ?? proj.tileSize,
                  strings: s,
                  sprite: actorSprite,
                  cache: widget.controller.imageCache,
                  onChanged: () {
                    actor.solid = actor.collider.enabled;
                    setModalState(() {});
                    widget.controller.markDirty();
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ActorBehavior>(
                  isExpanded: true,
                  initialValue: actor.behavior,
                  decoration: InputDecoration(
                    labelText: s.t('behavior'),
                    isDense: true,
                  ),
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
                    setModalState(() {
                      actor.isEnemy = v;
                      if (v && actor.contactDamage == 0) {
                        actor.contactDamage = 1;
                      }
                    });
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
                          decoration:
                              InputDecoration(labelText: s.t('max_hp')),
                          onChanged: (v) {
                            actor.maxHp = (int.tryParse(v) ?? 3).clamp(1, 99);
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
                            actor.contactDamage =
                                (int.tryParse(v) ?? 1).clamp(0, 10);
                            widget.controller.markDirty();
                          },
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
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
            );
          },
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
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s.t('trigger_inspector')}: ${trig.name}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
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
                      decoration:
                          InputDecoration(labelText: s.t('width_tiles')),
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
                      decoration:
                          InputDecoration(labelText: s.t('height_tiles')),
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
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scroll) => StatefulBuilder(
          builder: (ctx, setModalState) {
            final isStaticCam = scene.camera.mode == CameraMode.fixedPoint;
            return ListView(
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
                const Divider(height: 24),
                Text(s.t('camera_settings'),
                    style: const TextStyle(
                        color: Color(0xFFD175B8), fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                // ONLY 2 Camera options: Follow Player & Static (X, Y)
                DropdownButtonFormField<CameraMode>(
                  isExpanded: true,
                  initialValue:
                      isStaticCam ? CameraMode.fixedPoint : CameraMode.followPlayer,
                  decoration: InputDecoration(labelText: s.t('camera_mode')),
                  items: [
                    DropdownMenuItem(
                      value: CameraMode.followPlayer,
                      child: Text(s.t('cam_followPlayer'),
                          overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: CameraMode.fixedPoint,
                      child: Text(s.t('cam_static_xy'),
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() => scene.camera.mode = v);
                      widget.controller.markDirty();
                    }
                  },
                ),
                if (isStaticCam) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: scene.camera.fixedX.toStringAsFixed(1),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'Static X (tile)'),
                          onChanged: (v) {
                            final d = double.tryParse(v);
                            if (d != null) {
                              scene.camera.fixedX =
                                  d.clamp(0.0, scene.widthTiles.toDouble());
                              widget.controller.markDirty();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          initialValue: scene.camera.fixedY.toStringAsFixed(1),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'Static Y (tile)'),
                          onChanged: (v) {
                            final d = double.tryParse(v);
                            if (d != null) {
                              scene.camera.fixedY =
                                  d.clamp(0.0, scene.heightTiles.toDouble());
                              widget.controller.markDirty();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                    '${s.t('camera_zoom')}: ${scene.camera.zoom.toStringAsFixed(2)}x'),
                Slider(
                  value: scene.camera.zoom.clamp(0.5, 3.0),
                  min: 0.5,
                  max: 3.0,
                  divisions: 25,
                  onChanged: (v) {
                    setModalState(() => scene.camera.zoom =
                        double.parse(v.toStringAsFixed(2)));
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
                Text(
                    '${s.t('move_speed')}: ${scene.mechanics.moveSpeed.round()}'),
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
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(s.t('delete_scene')),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BottomToolBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _BottomToolBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.22) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: selected ? color : Colors.white70),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? Colors.white : Colors.white70,
              ),
            ),
          ],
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
  final bool isNavigateMode;
  final bool showCameraOverlay;
  final bool playerSelected;
  final String? selectedActorId;
  final String? selectedTriggerId;
  final String? selectedCollisionId;

  _SceneEditorPainter({
    required this.project,
    required this.scene,
    required this.tileset,
    required this.cache,
    required this.cellSize,
    required this.isNavigateMode,
    required this.showCameraOverlay,
    required this.playerSelected,
    required this.selectedActorId,
    required this.selectedTriggerId,
    required this.selectedCollisionId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgColor =
        RetroPalette.colorAt(project.palette, scene.backgroundColorIndex);
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    final pixelPaint = Paint()..filterQuality = FilterQuality.none;
    final tsImg = tileset != null ? cache.tilesetImage(tileset!.id) : null;
    final effectiveTs = (scene.tileSize ?? project.tileSize).toDouble();
    final pxScale = cellSize / effectiveTs;

    // 1. Render all visible Scene Layers in exact order
    for (final layer in scene.layers) {
      if (!layer.visible) continue;
      if (layer.type == SceneLayerType.parallaxBg) {
        final bgImg = cache.layerImage(scene.id, layer.id) ??
            cache.backgroundImage(scene.id);
        if (bgImg != null) {
          canvas.drawImageRect(
            bgImg,
            Rect.fromLTWH(
                0, 0, bgImg.width.toDouble(), bgImg.height.toDouble()),
            Offset.zero & size,
            pixelPaint,
          );
        }
      } else if (layer.isTileBased && tileset != null && tsImg != null) {
        final cols = tileset!.columns;
        final srcSize = tileset!.tileSize.toDouble();
        for (int y = 0; y < scene.heightTiles; y++) {
          for (int x = 0; x < scene.widthTiles; x++) {
            final ti = layer.tileAt(x, y, scene.widthTiles, scene.heightTiles);
            if (ti < 0) continue;
            final src = Rect.fromLTWH(
              (ti % cols) * srcSize,
              (ti ~/ cols) * srcSize,
              srcSize,
              srcSize,
            );
            final dst =
                Rect.fromLTWH(x * cellSize, y * cellSize, cellSize, cellSize);
            canvas.drawImageRect(tsImg, src, dst, pixelPaint);
          }
        }
      } else if (layer.type == SceneLayerType.entities) {
        _paintEntities(canvas, pixelPaint, effectiveTs, pxScale);
      }
    }

    // 2. Subtle Grid Lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (int x = 0; x <= scene.widthTiles; x++) {
      canvas.drawLine(
        Offset(x * cellSize, 0),
        Offset(x * cellSize, size.height),
        gridPaint,
      );
    }
    for (int y = 0; y <= scene.heightTiles; y++) {
      canvas.drawLine(
        Offset(0, y * cellSize),
        Offset(size.width, y * cellSize),
        gridPaint,
      );
    }

    // 3. ALWAYS-VISIBLE Soft Translucent Godot-Blue Collisions!
    for (int y = 0; y < scene.heightTiles; y++) {
      for (int x = 0; x < scene.widthTiles; x++) {
        if (scene.collisionAt(x, y) == CollisionType.solid) {
          final rect =
              Rect.fromLTWH(x * cellSize, y * cellSize, cellSize, cellSize);
          drawCollisionShape(
            canvas,
            rect,
            CollisionShapeKind.rect,
            fillColor: const Color(0x3329B6F6),
            strokeColor: const Color(0x774FC3F7),
            strokeWidth: 1.0,
          );
        }
      }
    }
    for (final z in scene.collisionShapes) {
      final isSel = isNavigateMode && z.id == selectedCollisionId;
      final rect = Rect.fromLTWH(
        z.x * pxScale,
        z.y * pxScale,
        z.width * pxScale,
        z.height * pxScale,
      );
      drawCollisionShape(
        canvas,
        rect,
        z.shape,
        fillColor: isSel ? const Color(0x5529B6F6) : const Color(0x3329B6F6),
        strokeColor:
            isSel ? const Color(0xFFFEE761) : const Color(0x884FC3F7),
        strokeWidth: isSel ? 1.8 : 1.1,
      );
    }

    // 4. Triggers (subtle overlay, crisp selection border ONLY in Navigate mode)
    for (final t in scene.triggers) {
      final rect = Rect.fromLTWH(
        t.x * cellSize,
        t.y * cellSize,
        t.width * cellSize,
        t.height * cellSize,
      );
      final isSel = isNavigateMode && t.id == selectedTriggerId;
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFFFEE761)
              .withValues(alpha: isSel ? 0.28 : 0.14),
      );
      if (isNavigateMode) {
        canvas.drawRect(
          rect,
          Paint()
            ..color = isSel
                ? const Color(0xFFFEE761)
                : const Color(0x66FEE761)
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSel ? 2.0 : 1.0,
        );
      }
    }

    // 5. Camera2D Frame Overlay (when Camera tool is active)
    if (showCameraOverlay) {
      final viewW = (project.resolutionWidth / scene.camera.zoom) * pxScale;
      final viewH = (project.resolutionHeight / scene.camera.zoom) * pxScale;
      final cx = scene.camera.mode == CameraMode.fixedPoint
          ? scene.camera.fixedX * cellSize
          : (project.playerStartX + 0.5) * cellSize;
      final cy = scene.camera.mode == CameraMode.fixedPoint
          ? scene.camera.fixedY * cellSize
          : (project.playerStartY + 0.5) * cellSize;
      final camRect =
          Rect.fromCenter(center: Offset(cx, cy), width: viewW, height: viewH);
      canvas.drawRect(
        camRect,
        Paint()
          ..color = const Color(0xFFD175B8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.drawCircle(
        Offset(cx, cy),
        4,
        Paint()..color = const Color(0xFFD175B8),
      );
    }
  }

  void _paintEntities(
    Canvas canvas,
    Paint pixelPaint,
    double effectiveTs,
    double pxScale,
  ) {
    // 1. Special Player Actor (GB Studio style!)
    final pRect = Rect.fromLTWH(
      project.playerStartX * cellSize,
      project.playerStartY * cellSize,
      cellSize,
      cellSize,
    );
    final pSpr = project.findSprite(project.playerSpriteId);
    final pImg = pSpr != null ? cache.spriteImage(pSpr.id) : null;
    if (pImg != null && pSpr != null) {
      canvas.drawImageRect(
        pImg,
        Rect.fromLTWH(0, 0, pSpr.frameWidth.toDouble(), pSpr.frameHeight.toDouble()),
        pRect,
        pixelPaint,
      );
    } else {
      canvas.drawRect(
        pRect.deflate(cellSize * 0.15),
        Paint()..color = const Color(0xFF2CE8F5),
      );
    }
    // Draw Player border & CollisionShape2D ONLY in Navigate mode (NO border in Paint mode!)
    if (isNavigateMode) {
      if (playerSelected) {
        _drawSelectionBox(canvas, pRect, const Color(0xFFFEE761));
      }
      if (project.playerCollider.enabled) {
        final pc = project.playerCollider;
        final colRect = Rect.fromLTWH(
          (project.playerStartX * effectiveTs +
                  (effectiveTs - pc.width) * 0.5 +
                  pc.offsetX) *
              pxScale,
          (project.playerStartY * effectiveTs +
                  (effectiveTs - pc.height) * 0.5 +
                  pc.offsetY) *
              pxScale,
          pc.width * pxScale,
          pc.height * pxScale,
        );
        drawCollisionShape(
          canvas,
          colRect,
          pc.shape,
          fillColor: playerSelected
              ? const Color(0x4429B6F6)
              : const Color(0x2229B6F6),
          strokeColor: playerSelected
              ? const Color(0xCC4FC3F7)
              : const Color(0x554FC3F7),
          strokeWidth: 1.0,
        );
      }
    }

    // 2. Scene Actors (NO green border in Paint mode; crisp selection frame ONLY in Navigate mode!)
    for (final a in scene.actors) {
      final rect = Rect.fromLTWH(
          a.x * cellSize, a.y * cellSize, cellSize, cellSize);
      final spr = project.findSprite(a.spriteId);
      final img = spr != null ? cache.spriteImage(spr.id) : null;
      if (img != null && spr != null) {
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, spr.frameWidth.toDouble(), spr.frameHeight.toDouble()),
          rect,
          pixelPaint,
        );
      } else {
        canvas.drawRect(
          rect.deflate(cellSize * 0.15),
          Paint()
            ..color = a.isEnemy
                ? const Color(0xFFFF0044)
                : const Color(0xFF63C74D),
        );
      }

      if (isNavigateMode) {
        final isSel = a.id == selectedActorId;
        if (isSel) {
          _drawSelectionBox(canvas, rect, const Color(0xFFFEE761));
        }
        // Built-in Actor CollisionShape2D preview (soft translucent Godot blue)
        if (a.collider.enabled && a.solid) {
          final ac = a.collider;
          final colRect = Rect.fromLTWH(
            (a.x * effectiveTs +
                    (effectiveTs - ac.width) * 0.5 +
                    ac.offsetX) *
                pxScale,
            (a.y * effectiveTs +
                    (effectiveTs - ac.height) * 0.5 +
                    ac.offsetY) *
                pxScale,
            ac.width * pxScale,
            ac.height * pxScale,
          );
          drawCollisionShape(
            canvas,
            colRect,
            ac.shape,
            fillColor:
                isSel ? const Color(0x4429B6F6) : const Color(0x2029B6F6),
            strokeColor:
                isSel ? const Color(0xCC4FC3F7) : const Color(0x554FC3F7),
            strokeWidth: 1.0,
          );
        }
      }
    }
  }

  /// Photoshop/Godot-style selection border + 4 tiny corner handles (only shown in Navigate mode!)
  void _drawSelectionBox(Canvas canvas, Rect rect, Color color) {
    canvas.drawRect(
      rect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final handlePaint = Paint()..color = color;
    const r = 2.5;
    for (final pt in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawRect(Rect.fromCircle(center: pt, radius: r), handlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SceneEditorPainter old) => true;
}
