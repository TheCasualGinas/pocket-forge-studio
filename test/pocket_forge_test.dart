import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_forge/data/demo_projects.dart';
import 'package:pocket_forge/engine/game_runtime.dart';
import 'package:pocket_forge/engine/retro_audio_service.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/services/html_exporter.dart';
import 'package:pocket_forge/services/project_storage.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/studio_home_screen.dart';

void main() {
  group('Data Models & Serialization', () {
    test('Demo project roundtrips cleanly through JSON', () {
      final original = DemoProjects.createStarterDemo();
      final jsonStr = original.toPrettyJson();
      final restored = GameProject.fromJsonString(jsonStr);

      expect(restored.name, original.name);
      expect(restored.resolutionWidth, 256);
      expect(restored.resolutionHeight, 144);
      expect(restored.scenes.length, 4);
      expect(restored.sprites.length, original.sprites.length);
      expect(restored.sprites.first.animations.containsKey('walk_left'), true);
      expect(restored.sprites.first.animations['walk_left']!.flipX, true);
      expect(restored.scenes[3].sceneType, SceneType.pointAndClick);
      expect(restored.scenes[3].camera.mode, CameraMode.fixedPoint);
    });

    test('Scene resize preserves existing tiles and clamps actors', () {
      final demo = DemoProjects.createStarterDemo();
      final sc = demo.scenes.first;
      final beforeTile = sc.tileAt(5, 5);
      sc.resize(12, 10);
      expect(sc.widthTiles, 12);
      expect(sc.heightTiles, 10);
      expect(sc.tileAt(5, 5), beforeTile);
      for (final a in sc.actors) {
        expect(a.x, lessThan(12));
        expect(a.y, lessThan(10));
      }
    });
  });

  group('GameRuntime Engine (4 Genres + Events + Camera)', () {
    test('Top-Down dialogue, choice menu, variable mutation, and nested If/Else scene change', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo);

      expect(runtime.currentScene.id, 'scene_village');
      expect(runtime.variables['has_key'], 0);

      // Place player right below Elder (at 7,5) facing up and interact
      runtime.playerX = 7 * 16.0;
      runtime.playerY = 6 * 16.0;
      runtime.playerFacing = 'up';
      runtime.pressA();

      expect(runtime.activeDialogue, isNotNull);
      // Reveal & dismiss Elder intro dialogue -> Choice Menu appears
      runtime.pressA();
      runtime.pressA();
      expect(runtime.activeChoices, isNotNull);
      expect(runtime.activeChoices!.choices.length, 2);

      // Pick option 0 ("Có, cho cháu xin!") -> sets has_key = 1 & shows confirmation dialogue
      runtime.chooseOption(0);
      expect(runtime.variables['has_key'], 1);
      expect(runtime.activeDialogue, isNotNull);
      runtime.pressA();
      runtime.pressA();
      expect(runtime.activeDialogue, isNull);

      // Move below Locked Door (at 16,3) facing up and interact -> opens & transitions to platformer!
      runtime.playerX = 16 * 16.0;
      runtime.playerY = 4 * 16.0;
      runtime.playerFacing = 'up';
      runtime.pressA();
      expect(runtime.activeDialogue, isNotNull);
      runtime.pressA();
      runtime.pressA();

      expect(runtime.currentScene.id, 'scene_platformer');
      expect(runtime.currentScene.sceneType, SceneType.platformer);
    });

    test('Platformer gravity, landing, jumping, and horizontal patrol AI work', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo, initialSceneId: 'scene_platformer');
      runtime.playerX = 2 * 16.0;
      runtime.playerY = 7 * 16.0;

      // Simulate falling onto floor (row 10 is solid)
      for (int i = 0; i < 60; i++) {
        runtime.update(0.016);
      }
      expect(runtime.playerOnGround, true);

      // Jump with A
      runtime.pressA();
      expect(runtime.playerVy, lessThan(0));
      expect(runtime.playerOnGround, false);

      // Verify patrolling slime moved from origin
      final slime = runtime.actors.firstWhere((a) => a.def.id == 'act_p_slime');
      expect((slime.x - slime.originX).abs(), greaterThan(1.0));
    });

    test('Adventure/Action projectile combat damages & defeats enemy and triggers onDefeat', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo, initialSceneId: 'scene_arena');

      // Dismiss intro dialogue
      expect(runtime.activeDialogue, isNotNull);
      runtime.pressA();
      runtime.pressA();
      expect(runtime.activeDialogue, isNull);

      // Position player facing Slime Boss directly to the right
      final boss = runtime.actors.firstWhere((a) => a.def.id == 'act_boss');
      runtime.playerX = boss.x - 40;
      runtime.playerY = boss.y;
      runtime.playerFacing = 'right';
      final initialCoins = runtime.variables['coins'] ?? 0;

      // Fire 3 fireballs to defeat 3-HP boss
      for (int shot = 0; shot < 3; shot++) {
        runtime.pressB();
        for (int t = 0; t < 25; t++) {
          runtime.update(0.016);
        }
      }

      expect(boss.visible, false);
      expect(runtime.variables['coins'], initialCoins + 5);
      expect(runtime.activeDialogue, isNotNull);
    });

    test('Point & Click direct tap interacts with Chest and zooms camera to 1.6x', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo, initialSceneId: 'scene_mystery');

      // Dismiss intro dialogue
      runtime.pressA();
      runtime.pressA();
      expect(runtime.camTargetZoom, closeTo(1.0, 0.01));

      // Tap directly on Chest at tile (11, 4)
      runtime.tapWorld(11 * 16.0 + 8, 4 * 16.0 + 8);
      expect(runtime.camTargetZoom, closeTo(1.6, 0.01));
      expect(runtime.activeDialogue, isNotNull);

      // Step frames and verify smooth zoom progresses
      for (int i = 0; i < 20; i++) {
        runtime.update(0.016);
      }
      expect(runtime.camZoom, greaterThan(1.2));
    });
  });

  group('Audio Synth, Storage & HTML Export', () {
    test('RetroAudioService synthesizes valid PCM WAV headers for all presets', () {
      for (final preset in ['coin', 'jump', 'talk', 'shoot', 'hit', 'door', 'win', 'select']) {
        final wav = RetroAudioService.synthesizePresetWav(preset);
        expect(wav.length, greaterThan(100));
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      }
    });

    test('ProjectStorage saves, loads, and exports standalone HTML & JSON', () async {
      final tempDir = await Directory.systemTemp.createTemp('pocket_forge_test_');
      try {
        final storage = ProjectStorage(baseDirProvider: () async => tempDir);
        final list = await storage.loadAllProjects();
        expect(list.length, 1);

        final htmlFile = await storage.exportHtmlFile(list.first);
        expect(await htmlFile.exists(), true);
        final html = await htmlFile.readAsString();
        expect(html, contains('<!DOCTYPE html>'));
        expect(html, contains('const PROJECT ='));
        expect(html, contains('scene_village'));
        expect(html, contains('scene_platformer'));

        final jsonFile = await storage.exportJsonFile(list.first);
        expect(await jsonFile.exists(), true);
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('HtmlExporter escapes script closing tags cleanly', () {
      final blank = DemoProjects.createBlankProject(name: 'Test </script> Game');
      final html = HtmlExporter.generateStandaloneHtml(blank);
      expect(html, isNot(contains('</script> Game')));
    });
  });

  group('UI Widget Tests (Portrait, Landscape, VI/EN)', () {
    testWidgets('Renders studio in Portrait & Landscape and switches VI/EN + tabs',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('pocket_forge_ui_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final storage = ProjectStorage(baseDirProvider: () async => tempDir);
      final controller = EditorController(
        storage: storage,
        enableImageCache: false,
      );
      final strings = AppStrings(initialLang: AppLang.vi);
      await tester.runAsync(() => controller.initialize());
      addTearDown(() {
        controller.dispose();
        strings.dispose();
      });

      // Portrait phone size
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: StudioHomeScreen(controller: controller, strings: strings),
        ),
      );
      await tester.pump();

      // Vietnamese mode initially
      expect(find.text('VI'), findsOneWidget);
      expect(find.text('CHƠI'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Toggle to English
      await tester.tap(find.text('VI'));
      await tester.pump();
      expect(find.text('EN'), findsOneWidget);
      expect(find.text('PLAY'), findsOneWidget);

      // Navigate tabs: Events -> Assets -> Project
      await tester.tap(find.text('Events'));
      await tester.pump();
      await tester.tap(find.text('Assets'));
      await tester.pump();
      await tester.tap(find.text('Project'));
      await tester.pump();
      expect(find.text('Export .HTML Game'), findsOneWidget);

      // Rotate to Landscape and verify NavigationRail renders cleanly
      tester.view.physicalSize = const Size(892, 412);
      await tester.pump();
      expect(find.byType(NavigationRail), findsOneWidget);
    });
  });
}
