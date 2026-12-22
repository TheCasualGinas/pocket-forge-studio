import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/assets_editor_tab.dart';
import 'package:pocket_forge/ui/screens/event_editor_tab.dart';
import 'package:pocket_forge/ui/screens/playtest_screen.dart';
import 'package:pocket_forge/ui/screens/project_tab.dart';
import 'package:pocket_forge/ui/screens/scene_editor_tab.dart';

/// Root responsive workspace supporting both Portrait (NavigationBar) and Landscape (NavigationRail).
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
          SceneEditorTab(
            controller: widget.controller,
            strings: s,
            onJumpToEvents: () => setState(() => _tabIndex = 1),
          ),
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
                titleSpacing: 12,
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
                  // 1-tap Bilingual VI / EN toggle
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(38, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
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
                              initialSceneId: widget.controller.currentScene?.id,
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
                          onDestinationSelected: (i) =>
                              setState(() => _tabIndex = i),
                          destinations: [
                            NavigationRailDestination(
                              icon: const Icon(Icons.map_outlined),
                              selectedIcon: const Icon(Icons.map),
                              label: Text(s.t('tab_scene')),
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
                      onDestinationSelected: (i) =>
                          setState(() => _tabIndex = i),
                      destinations: [
                        NavigationDestination(
                          icon: const Icon(Icons.map_outlined),
                          selectedIcon: const Icon(Icons.map),
                          label: s.t('tab_scene'),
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
