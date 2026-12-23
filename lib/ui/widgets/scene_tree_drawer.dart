import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/state/editor_controller.dart';

/// Godot + Photoshop inspired Collapsible Right-Side Scene Tree & Layer Panel.
/// Shows all visual Layers (Parallax BG, TileMap, Foreground, UI/HUD) AND all Objects
/// nested under Entities (★ Player, Actors, Triggers), plus Camera2D and Collisions.
class SceneTreeDrawer extends StatefulWidget {
  final EditorController controller;
  final GameProject project;
  final GameScene scene;
  final AppStrings strings;
  final bool playerSelected;
  final String? selectedCollisionId;
  final VoidCallback onClose;
  final VoidCallback onSelectPlayer;
  final VoidCallback onInspectPlayer;
  final void Function(GameActor actor) onSelectActor;
  final void Function(GameActor actor) onInspectActor;
  final void Function(GameTrigger trig) onSelectTrigger;
  final void Function(GameTrigger trig) onInspectTrigger;
  final VoidCallback onAddActorQuick;
  final VoidCallback onAddTriggerQuick;
  final VoidCallback onSelectCamera;
  final VoidCallback onSelectCollisionTool;
  final void Function(SceneLayer layer) onEditLayer;
  final VoidCallback onAddLayer;

  const SceneTreeDrawer({
    super.key,
    required this.controller,
    required this.project,
    required this.scene,
    required this.strings,
    required this.playerSelected,
    required this.selectedCollisionId,
    required this.onClose,
    required this.onSelectPlayer,
    required this.onInspectPlayer,
    required this.onSelectActor,
    required this.onInspectActor,
    required this.onSelectTrigger,
    required this.onInspectTrigger,
    required this.onAddActorQuick,
    required this.onAddTriggerQuick,
    required this.onSelectCamera,
    required this.onSelectCollisionTool,
    required this.onEditLayer,
    required this.onAddLayer,
  });

  @override
  State<SceneTreeDrawer> createState() => _SceneTreeDrawerState();
}

class _SceneTreeDrawerState extends State<SceneTreeDrawer> {
  bool _entitiesExpanded = true;

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final scene = widget.scene;
    final activeLayerId = widget.controller.currentLayer?.id;

    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: Color(0xF5131728),
        border: Border(left: BorderSide(color: Color(0xFF343D5E), width: 1.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 14,
            offset: Offset(-4, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: const BoxDecoration(
              color: Color(0xFF1A2036),
              border: Border(bottom: BorderSide(color: Color(0xFF2B3352))),
            ),
            child: Row(
              children: [
                const Icon(Icons.account_tree,
                    size: 16, color: Color(0xFF2CE8F5)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.t('scene_tree'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: s.t('add_layer'),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: const Icon(Icons.add,
                      size: 18, color: Color(0xFF2CE8F5)),
                  onPressed: widget.onAddLayer,
                ),
                IconButton(
                  tooltip: s.t('close'),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: const Icon(Icons.chevron_right,
                      size: 20, color: Colors.white70),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),

          // Scrollable Godot-style Node & Layer Hierarchy
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
              children: [
                for (final layer in scene.layers) ...[
                  if (layer.type == SceneLayerType.entities)
                    _buildEntitiesBranch(layer, s)
                  else
                    _buildLayerNode(layer, activeLayerId == layer.id, s),
                ],

                const Divider(height: 16, color: Color(0xFF2B3352)),

                // Camera2D Node (2 simple options: Follow Player / Static X,Y)
                _TreeTile(
                  icon: Icons.videocam,
                  iconColor: const Color(0xFFD175B8),
                  title: 'Camera2D',
                  subtitle: scene.camera.mode == CameraMode.fixedPoint
                      ? 'Static (${scene.camera.fixedX.toStringAsFixed(0)}, ${scene.camera.fixedY.toStringAsFixed(0)}) • ${scene.camera.zoom.toStringAsFixed(1)}x'
                      : 'Follow Player • ${scene.camera.zoom.toStringAsFixed(1)}x',
                  selected: false,
                  onTap: widget.onSelectCamera,
                ),

                // CollisionShapes Node
                _TreeTile(
                  icon: Icons.crop_free,
                  iconColor: const Color(0xFF4FC3F7),
                  title: 'Collisions',
                  subtitle:
                      '${scene.collisionShapes.length + scene.collisions.where((c) => c == CollisionType.solid).length} shapes',
                  selected: widget.selectedCollisionId != null,
                  onTap: widget.onSelectCollisionTool,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLayerNode(SceneLayer layer, bool isActive, AppStrings s) {
    final (IconData icon, Color color) = switch (layer.type) {
      SceneLayerType.parallaxBg => (Icons.landscape, const Color(0xFF63C74D)),
      SceneLayerType.tile => (Icons.grid_on, const Color(0xFF2CE8F5)),
      SceneLayerType.foreground => (Icons.flip_to_front, const Color(0xFFFEAE34)),
      SceneLayerType.ui => (Icons.dashboard_customize, const Color(0xFFFEE761)),
      SceneLayerType.entities => (Icons.groups, const Color(0xFF63C74D)),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF1F2B47) : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: isActive ? const Color(0xFF2CE8F5) : Colors.transparent,
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: () => widget.controller.selectLayer(layer.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Row(
            children: [
              Icon(icon, size: 15, color: layer.visible ? color : Colors.white24),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  layer.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                    color: layer.visible ? Colors.white : Colors.white38,
                  ),
                ),
              ),
              if (layer.type == SceneLayerType.parallaxBg ||
                  layer.type == SceneLayerType.ui)
                InkWell(
                  onTap: () => widget.onEditLayer(layer),
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: Icon(Icons.tune, size: 14, color: Colors.white54),
                  ),
                ),
              InkWell(
                onTap: () {
                  widget.controller.pushUndoSnapshot();
                  layer.visible = !layer.visible;
                  widget.controller.markDirty();
                },
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(
                    layer.visible ? Icons.visibility : Icons.visibility_off,
                    size: 14,
                    color: layer.visible ? Colors.white60 : Colors.white24,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEntitiesBranch(SceneLayer layer, AppStrings s) {
    final scene = widget.scene;
    final proj = widget.project;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Entities Group Header
        Container(
          margin: const EdgeInsets.only(top: 2, bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF192036),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () =>
                    setState(() => _entitiesExpanded = !_entitiesExpanded),
                child: Icon(
                  _entitiesExpanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: Colors.white60,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.groups, size: 14, color: Color(0xFF63C74D)),
              const SizedBox(width: 5),
              Expanded(
                child: GestureDetector(
                  onTap: () =>
                      setState(() => _entitiesExpanded = !_entitiesExpanded),
                  child: Text(
                    '${layer.name} (${1 + scene.actors.length + scene.triggers.length})',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF63C74D),
                    ),
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  widget.controller.pushUndoSnapshot();
                  layer.visible = !layer.visible;
                  widget.controller.markDirty();
                },
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(
                    layer.visible ? Icons.visibility : Icons.visibility_off,
                    size: 14,
                    color: layer.visible ? Colors.white60 : Colors.white24,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_entitiesExpanded) ...[
          // Special GB Studio Player Actor node!
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: _TreeTile(
              icon: Icons.star,
              iconColor: const Color(0xFFFEE761),
              title: 'Player',
              subtitle:
                  '(${proj.playerStartX}, ${proj.playerStartY}) • ${proj.playerCollider.enabled ? '${proj.playerCollider.width.round()}×${proj.playerCollider.height.round()}' : 'No Col'}',
              selected: widget.playerSelected,
              onTap: widget.onSelectPlayer,
              trailingIcon: Icons.tune,
              onTrailingTap: widget.onInspectPlayer,
            ),
          ),

          // All Actors in Scene
          for (final a in scene.actors)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: _TreeTile(
                icon: a.isEnemy ? Icons.bug_report : Icons.person_pin_circle,
                iconColor: a.isEnemy
                    ? const Color(0xFFFF5252)
                    : const Color(0xFF63C74D),
                title: a.name,
                subtitle: '(${a.x}, ${a.y})',
                selected: widget.controller.selectedActorId == a.id,
                onTap: () => widget.onSelectActor(a),
                trailingIcon: Icons.tune,
                onTrailingTap: () => widget.onInspectActor(a),
              ),
            ),

          // All Triggers in Scene
          for (final t in scene.triggers)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: _TreeTile(
                icon: Icons.bolt,
                iconColor: const Color(0xFFFEE761),
                title: t.name,
                subtitle: '(${t.x}, ${t.y}) ${t.width}×${t.height}',
                selected: widget.controller.selectedTriggerId == t.id,
                onTap: () => widget.onSelectTrigger(t),
                trailingIcon: Icons.tune,
                onTrailingTap: () => widget.onInspectTrigger(t),
              ),
            ),

          // Quick Add Object buttons inside Entities tree
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 4, bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: _MiniTreeAddBtn(
                    icon: Icons.person_add_alt_1,
                    label: '+ Actor',
                    color: const Color(0xFF63C74D),
                    onTap: widget.onAddActorQuick,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _MiniTreeAddBtn(
                    icon: Icons.bolt,
                    label: '+ Trigger',
                    color: const Color(0xFFFEE761),
                    onTap: widget.onAddTriggerQuick,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TreeTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final IconData? trailingIcon;
  final VoidCallback? onTrailingTap;

  const _TreeTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.trailingIcon,
    this.onTrailingTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF233252) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: selected ? const Color(0xFFFEE761) : Colors.transparent,
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              Icon(icon, size: 14, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.normal,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 9.5, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              if (trailingIcon != null && onTrailingTap != null)
                InkWell(
                  onTap: onTrailingTap,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(trailingIcon, size: 14, color: Colors.white60),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTreeAddBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MiniTreeAddBtn({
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
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w600, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
