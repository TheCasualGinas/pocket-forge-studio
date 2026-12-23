import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/widgets/collider_editor_widget.dart';
import 'package:pocket_forge/ui/widgets/sprite_preview.dart';

/// Dedicated GB Studio + Godot Inspector for the special Player Actor:
/// - Choose Player Sprite & Default Animation (with live preview)
/// - Configure built-in CollisionShape2D (size, shape, offset, enabled)
/// - Configure Max HP and Spawn Tile (X, Y)
Future<void> showPlayerInspectorSheet({
  required BuildContext context,
  required EditorController controller,
  required GameProject project,
  required GameScene scene,
  required AppStrings strings,
}) async {
  final s = strings;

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
          final playerSprite = project.findSprite(project.playerSpriteId);
          final animKeys = playerSprite != null && playerSprite.animations.isNotEmpty
              ? playerSprite.animations.keys.toList()
              : ['idle_down', 'walk_down', 'walk_left', 'walk_right', 'walk_up'];
          final curAnim = animKeys.contains(project.playerDefaultAnim)
              ? project.playerDefaultAnim
              : animKeys.first;

          return ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0x33FEE761),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFEE761)),
                    ),
                    child: const Icon(Icons.star,
                        size: 18, color: Color(0xFFFEE761)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('player_settings'),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          s.t('player_actor'),
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFFFEE761)),
                        ),
                      ],
                    ),
                  ),
                  if (playerSprite != null)
                    SpriteFrameThumb(
                      sprite: playerSprite,
                      cache: controller.imageCache,
                      size: 38,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Sprite selector
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue:
                    project.sprites.any((sp) => sp.id == project.playerSpriteId)
                        ? project.playerSpriteId
                        : (project.sprites.isNotEmpty
                            ? project.sprites.first.id
                            : null),
                decoration: InputDecoration(
                  labelText: s.t('player_sprite'),
                  isDense: true,
                ),
                items: project.sprites
                    .map((sp) => DropdownMenuItem(
                          value: sp.id,
                          child: Text(sp.name, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  controller.pushUndoSnapshot();
                  setModalState(() => project.playerSpriteId = v);
                  controller.markDirty();
                },
              ),
              const SizedBox(height: 10),

              // Default Animation selector
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: curAnim,
                decoration: InputDecoration(
                  labelText: s.t('default_anim'),
                  isDense: true,
                ),
                items: animKeys
                    .map((k) => DropdownMenuItem(
                          value: k,
                          child: Text(k, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  controller.pushUndoSnapshot();
                  setModalState(() => project.playerDefaultAnim = v);
                  controller.markDirty();
                },
              ),
              const SizedBox(height: 10),

              // Spawn X, Y and Max HP
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: '${project.playerStartX}',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Start X',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        project.playerStartX =
                            (int.tryParse(v) ?? project.playerStartX)
                                .clamp(0, scene.widthTiles - 1);
                        controller.markDirty();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: '${project.playerStartY}',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Start Y',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        project.playerStartY =
                            (int.tryParse(v) ?? project.playerStartY)
                                .clamp(0, scene.heightTiles - 1);
                        controller.markDirty();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: '${project.playerMaxHp}',
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: s.t('max_hp'),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        project.playerMaxHp =
                            (int.tryParse(v) ?? project.playerMaxHp)
                                .clamp(1, 20);
                        controller.markDirty();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Built-in Player CollisionShape2D editor!
              ColliderEditorWidget(
                collider: project.playerCollider,
                tileSize: scene.tileSize ?? project.tileSize,
                strings: s,
                sprite: playerSprite,
                cache: controller.imageCache,
                onChanged: () {
                  setModalState(() {});
                  controller.markDirty();
                },
              ),
            ],
          );
        },
      ),
    ),
  );
}
