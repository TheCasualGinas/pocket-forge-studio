import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/assets_editor_tab.dart';
import 'package:pocket_forge/ui/screens/event_editor_tab.dart';
import 'package:pocket_forge/ui/screens/playtest_screen.dart';
import 'package:pocket_forge/ui/screens/project_tab.dart';
import 'package:pocket_forge/ui/screens/scene_editor_tab.dart';
import 'package:pocket_forge/ui/screens/world_canvas_tab.dart';

/// Root responsive workspace:
/// - Tab 0 (Main View): GB Studio-style World Canvas (blank infinite board with floating Scene cards).
///   Tapping any Scene card enters Scene Detail Mode with 3 modes: Map & Layers | Objects & Camera | Event Scripting!
/// - Tab 1: Events quick view
/// - Tab 2: Assets Studio (Sprites, Tilesets, Audio, Fonts + Sync assets/ folder)
/// - Tab 3: Project Settings, Global Variables & Export HTML/JSON
class StudioHomeScreen extends StatefulWidget {
  final EditorController controller;
  final AppStrings strings;

  const StudioHomeScreen({
    super.key,
    required this.controller,
    required this.strings,
  });

  @override
  State<StudioHomeScreen> createState() => _StudioHomeScreenState();
}

class _StudioHomeScreenState extends State<StudioHomeScreen> {
  int _tabIndex = 0;

  /// When null, Tab 0 shows the GB Studio World Canvas.
  /// When non-null (0=Map&Layers, 1=Objects&Camera, 2=Events), Tab 0 shows the active Scene Editor!
  int? _sceneDetailMode;

  void _openSceneDetail(GameScene scene, int mode) {
    widget.controller.selectScene(scene.id);
    setState(() {
      _tabIndex = 0;
      _sceneDetailMode = mode;
    });
  }

  Widget _buildWorldOrSceneView(AppStrings s) {
    if (_sceneDetailMode == null) {
      return WorldCanvasTab(
        controller: widget.controller,
        strings: s,
        onOpenSceneDetail: _openSceneDetail,
      );
    }

    final sc = widget.controller.currentScene;
    return Column(
      children: [
        // Focused Scene Mode Bar: ← World | Map & Layers | Objects & Camera | Events
        Container(
          color: const Color(0xFF121626),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () => setState(() => _sceneDetailMode = null),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: Text(
                  s.t('tab_world'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.layers, size: 14),
                        label: Text(s.t('mode_map'),
                            style: const TextStyle(fontSize: 11)),
                        selected: _sceneDetailMode == 0,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _sceneDetailMode = 0),
                      ),
                      const SizedBox(width: 4),
                      ChoiceChip(
                        avatar: const Icon(Icons.person_pin_circle, size: 14),
                        label: Text(s.t('mode_objects'),
                            style: const TextStyle(fontSize: 11)),
                        selected: _sceneDetailMode == 1,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _sceneDetailMode = 1),
                      ),
                      const SizedBox(width: 4),
                      ChoiceChip(
                        avatar: const Icon(Icons.bolt, size: 14),
                        label: Text(s.t('mode_events'),
                            style: const TextStyle(fontSize: 11)),
                        selected: _sceneDetailMode == 2,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _sceneDetailMode = 2),
                      ),
                    ],
                  ),
                ),
              ),
              if (sc != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    sc.name,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFFEE761),
                        fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _sceneDetailMode == 2
              ? EventEditorTab(
                  controller: widget.controller,
                  strings: s,
                )
              : SceneEditorTab(
                  controller: widget.controller,
                  strings: s,
                  initialTool: _sceneDetailMode == 1
                      ? SceneEditTool.actor
                      : SceneEditTool.tile,
                  onJumpToEvents: () => setState(() => _sceneDetailMode = 2),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, widget.strings]),
      builder: (context, _) {
        final s = widget.strings;
        final proj = widget.controller.project;

        if (widget.controller.isLoading || proj == null) {
          return const Scaffold(
            backgroundColor: Color(0xFF0E101A),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final pages = [
          _buildWorldOrSceneView(s),
          EventEditorTab(
            controller: widget.controller,
            strings: s,
          ),
          AssetsEditorTab(
            controller: widget.controller,
            strings: s,
          ),
          ProjectTab(
            controller: widget.controller,
            strings: s,
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape = constraints.maxWidth > constraints.maxHeight &&
                constraints.maxWidth > 620;

            return Scaffold(
              appBar: AppBar(
                backgroundColor: const Color(0xFF141829),
                leading: Navigator.of(context).canPop()
                    ? IconButton(
                        icon: const Icon(Icons.home_outlined),
                        tooltip: s.t('back_to_hub'),
                        onPressed: () async {
                          await widget.controller.saveCurrentProject();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      )
                    : null,
                titleSpacing: 8,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      proj.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${proj.resolutionWidth}×${proj.resolutionHeight} • ${proj.scenes.length} scenes',
                      style: const TextStyle(fontSize: 10, color: Colors.white54),
                    ),
                  ],
                ),
                actions: [
                  if (widget.controller.canUndo)
                    IconButton(
                      icon: const Icon(Icons.undo, size: 20),
                      onPressed: () => widget.controller.undo(),
                    ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(36, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                    ),
                    onPressed: () => s.toggle(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF262B44),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF5A6988)),
                      ),
                      child: Text(
                        s.isVi ? 'VI' : 'EN',
                        style: const TextStyle(
                          color: Color(0xFF2CE8F5),
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save_outlined, size: 20),
                    tooltip: s.t('save'),
                    onPressed: () async {
                      await widget.controller.saveCurrentProject();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(s.t('saved')),
                            duration: const Duration(milliseconds: 1100),
                          ),
                        );
                      }
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8, left: 2),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF3E8948),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () async {
                        await widget.controller.saveCurrentProject();
                        if (!context.mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlaytestScreen(
                              project: proj,
                              cache: widget.controller.imageCache,
                              strings: s,
                              initialSceneId: _sceneDetailMode != null
                                  ? widget.controller.currentScene?.id
                                  : proj.startSceneId,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: Text(
                        s.t('play'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
              body: isLandscape
                  ? Row(
                      children: [
                        NavigationRail(
                          backgroundColor: const Color(0xFF141829),
                          selectedIndex: _tabIndex,
                          labelType: NavigationRailLabelType.all,
                          onDestinationSelected: (i) => setState(() {
                            if (i == 0 && _tabIndex == 0) {
                              _sceneDetailMode = null;
                            }
                            _tabIndex = i;
                          }),
                          destinations: [
                            NavigationRailDestination(
                              icon: const Icon(Icons.hub_outlined),
                              selectedIcon: const Icon(Icons.hub),
                              label: Text(s.t('tab_world')),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.bolt_outlined),
                              selectedIcon: const Icon(Icons.bolt),
                              label: Text(s.t('tab_events')),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.animation_outlined),
                              selectedIcon: const Icon(Icons.animation),
                              label: Text(s.t('tab_assets')),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.folder_outlined),
                              selectedIcon: const Icon(Icons.folder),
                              label: Text(s.t('tab_project')),
                            ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: pages[_tabIndex]),
                      ],
                    )
                  : pages[_tabIndex],
              bottomNavigationBar: isLandscape
                  ? null
                  : NavigationBar(
                      backgroundColor: const Color(0xFF141829),
                      height: 60,
                      selectedIndex: _tabIndex,
                      onDestinationSelected: (i) => setState(() {
                        if (i == 0 && _tabIndex == 0) {
                          _sceneDetailMode = null;
                        }
                        _tabIndex = i;
                      }),
                      destinations: [
                        NavigationDestination(
                          icon: const Icon(Icons.hub_outlined),
                          selectedIcon: const Icon(Icons.hub),
                          label: s.t('tab_world'),
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.bolt_outlined),
                          selectedIcon: const Icon(Icons.bolt),
                          label: s.t('tab_events'),
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.animation_outlined),
                          selectedIcon: const Icon(Icons.animation),
                          label: s.t('tab_assets'),
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.folder_outlined),
                          selectedIcon: const Icon(Icons.folder),
                          label: s.t('tab_project'),
                        ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}
