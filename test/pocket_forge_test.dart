import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_forge/data/demo_projects.dart';
import 'package:pocket_forge/engine/game_runtime.dart';
import 'package:pocket_forge/engine/retro_audio_service.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/models/game_event.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/scene_preset.dart';
import 'package:pocket_forge/services/html_exporter.dart';
import 'package:pocket_forge/services/project_storage.dart';
import 'package:pocket_forge/services/update_service.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/project_hub_screen.dart';
import 'package:pocket_forge/ui/screens/studio_home_screen.dart';
import 'package:pocket_forge/ui/screens/world_canvas_tab.dart';

void main() {
  group('Data Models, Layers & v1->v2 Migration', () {
    test('Demo project roundtrips cleanly through JSON with layers, fonts, and world coords', () {
      final original = DemoProjects.createStarterDemo();
      final jsonStr = original.toPrettyJson();
      final restored = GameProject.fromJsonString(jsonStr);

      expect(restored.schemaVersion, GameProject.currentSchemaVersion);
      expect(restored.name, original.name);
      expect(restored.resolutionWidth, 256);
      expect(restored.resolutionHeight, 144);
      expect(restored.scenes.length, 4);
      expect(restored.scenes.first.layers.length, greaterThanOrEqualTo(6));
      expect(restored.scenes.first.linkedSceneIds(), contains('scene_platformer'));
      expect(restored.fonts.any((f) => f.id == 'font_unifont'), true);
      expect(restored.defaultFontId, 'font_unifont');
    });

    test('Legacy v1 JSON migrates automatically to v2 layers, fonts, and local vars without data loss', () {
      final v1Json = '''
      {
        "version": 1,
        "id": "legacy_v1",
        "name": "Old v1 Project",
        "startSceneId": "s1",
        "playerSpriteId": "spr_hero",
        "scenes": [{
          "id": "s1",
          "name": "Legacy Room",
          "widthTiles": 8,
          "heightTiles": 6,
          "tilesetId": "ts_main",
          "tiles": ${List<int>.filled(48, 2)},
          "collisions": ${List<int>.filled(48, 0)}
        }]
      }
      ''';
      final migrated = GameProject.fromJsonString(v1Json);
      expect(migrated.scenes.length, 1);
      final sc = migrated.scenes.first;
      expect(sc.layers.any((l) => l.type == SceneLayerType.parallaxBg), true);
      expect(sc.layers.any((l) => l.type == SceneLayerType.foreground), true);
      expect(sc.layers.any((l) => l.type == SceneLayerType.ui), true);
      expect(sc.tileAt(3, 3), 2);
      expect(sc.localVariables.length, greaterThanOrEqualTo(3));
      expect(migrated.fonts.any((f) => f.id == 'font_unifont'), true);
    });

    test('Scene resize preserves tiles across multiple layers and clamps actors', () {
      final demo = DemoProjects.createStarterDemo();
      final sc = demo.scenes.first;
      final decorLayer = sc.layers.firstWhere((l) => l.id == 'layer_decor');
      sc.setTile(4, 4, 7, layerId: decorLayer.id);

      final beforeGround = sc.tileAt(5, 5);
      sc.resize(12, 10);
      expect(sc.widthTiles, 12);
      expect(sc.heightTiles, 10);
      expect(sc.tileAt(5, 5), beforeGround);
      expect(sc.tileAt(4, 4, layerId: decorLayer.id), 7);
      for (final a in sc.actors) {
        expect(a.x, lessThan(12));
        expect(a.y, lessThan(10));
      }
    });
  });

  group('GameRuntime Engine (4 Genres + Global/Local Vars + Camera)', () {
    test('Top-Down dialogue, choice menu, global variable mutation, and nested If/Else scene change', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo);

      expect(runtime.currentScene.id, 'scene_village');
      expect(runtime.variables['has_key'], 0);

      runtime.playerX = 7 * 16.0;
      runtime.playerY = 6 * 16.0;
      runtime.playerFacing = 'up';
      runtime.pressA();

      expect(runtime.activeDialogue, isNotNull);
      runtime.pressA();
      runtime.pressA();
      expect(runtime.activeChoices, isNotNull);

      runtime.chooseOption(0);
      expect(runtime.variables['has_key'], 1);
      runtime.pressA();
      runtime.pressA();

      runtime.playerX = 16 * 16.0;
      runtime.playerY = 4 * 16.0;
      runtime.playerFacing = 'up';
      runtime.pressA();
      runtime.pressA();
      runtime.pressA();

      expect(runtime.currentScene.id, 'scene_platformer');
      expect(runtime.currentScene.sceneType, SceneType.platformer);
    });

    test('GB Studio Local Variables are scoped per Actor and reset automatically on scene leave', () {
      final proj = DemoProjects.createStarterDemo();
      final sc = proj.scenes.first;
      final testActor = GameActor(
        id: 'act_local_test',
        name: 'Local Counter',
        spriteId: 'spr_chest',
        x: 4,
        y: 5,
        onInteractEvents: [
          GameEvent(id: 'l1', type: GameEventType.setVariable, params: {
            'varScope': 'local',
            'varName': 'L0',
            'op': 'add',
            'value': 1,
          }),
          GameEvent(id: 'l2', type: GameEventType.setVariable, params: {
            'varScope': 'global',
            'varName': 'coins',
            'op': 'add',
            'value': 10,
          }),
          GameEvent(id: 'l3', type: GameEventType.showDialogue, params: {
            'speaker': 'Chest',
            'text': 'Local={L:L0}, Global={coins}',
          }),
        ],
      );
      sc.actors.add(testActor);

      final rt = GameRuntime(project: proj);
      rt.playerX = 4 * 16.0;
      rt.playerY = 6 * 16.0;
      rt.playerFacing = 'up';

      // Interact twice: L0 becomes 2, Global coins becomes 20
      rt.pressA();
      expect(rt.activeDialogue!.fullText, 'Local=1, Global=10');
      rt.pressA();
      rt.pressA();

      rt.pressA();
      expect(rt.activeDialogue!.fullText, 'Local=2, Global=20');
      rt.pressA();
      rt.pressA();

      // Leave scene and return -> Local L0 resets to 0, Global coins stays 20!
      rt.loadScene('scene_platformer', spawnX: 2, spawnY: 8);
      rt.loadScene('scene_village', spawnX: 4, spawnY: 6, facing: 'up');
      rt.pressA();
      expect(rt.activeDialogue!.fullText, 'Local=1, Global=30');
    });

    test('Platformer gravity, landing, jumping, and horizontal patrol AI work', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo, initialSceneId: 'scene_platformer');
      runtime.playerX = 2 * 16.0;
      runtime.playerY = 7 * 16.0;

      for (int i = 0; i < 60; i++) {
        runtime.update(0.016);
      }
      expect(runtime.playerOnGround, true);

      runtime.pressA();
      expect(runtime.playerVy, lessThan(0));
      expect(runtime.playerOnGround, false);

      final slime = runtime.actors.firstWhere((a) => a.def.id == 'act_p_slime');
      expect((slime.x - slime.originX).abs(), greaterThan(1.0));
    });

    test('Adventure/Action projectile combat damages & defeats enemy and triggers onDefeat', () {
      final demo = DemoProjects.createStarterDemo();
      final runtime = GameRuntime(project: demo, initialSceneId: 'scene_arena');

      runtime.pressA();
      runtime.pressA();

      final boss = runtime.actors.firstWhere((a) => a.def.id == 'act_boss');
      runtime.playerX = boss.x - 40;
      runtime.playerY = boss.y;
      runtime.playerFacing = 'right';
      final initialCoins = runtime.variables['coins'] ?? 0;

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

      runtime.pressA();
      runtime.pressA();
      expect(runtime.camTargetZoom, closeTo(1.0, 0.01));

      runtime.tapWorld(11 * 16.0 + 8, 4 * 16.0 + 8);
      expect(runtime.camTargetZoom, closeTo(1.6, 0.01));
      expect(runtime.activeDialogue, isNotNull);

      for (int i = 0; i < 20; i++) {
        runtime.update(0.016);
      }
      expect(runtime.camZoom, greaterThan(1.2));
    });
  });

  group('Folder Storage, Asset Auto-Sync, Audio Synth, Auto-Update & HTML Export', () {
    test('RetroAudioService synthesizes valid PCM WAV headers for all presets', () {
      for (final preset in ['coin', 'jump', 'talk', 'shoot', 'hit', 'door', 'win', 'select']) {
        final wav = RetroAudioService.synthesizePresetWav(preset);
        expect(wav.length, greaterThan(100));
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      }
    });

    test('Folder-based ProjectStorage creates per-project assets/ subfolders and auto-syncs dropped files', () async {
      final tempDir = await Directory.systemTemp.createTemp('pocket_forge_folder_');
      try {
        final storage = ProjectStorage(baseDirProvider: () async => tempDir);
        final list = await storage.loadAllProjects();
        expect(list.length, 1);
        final proj = list.first;
        expect(proj.folderPath, isNotNull);
        expect(await File('${proj.folderPath}/project.json').exists(), true);
        expect(await Directory('${proj.folderPath}/assets/sprites').exists(), true);
        expect(await Directory('${proj.folderPath}/assets/fonts').exists(), true);

        // Simulate user dropping external audio & font files directly into assets/ folder!
        final wavBytes = RetroAudioService.synthesizePresetWav('win');
        await File('${proj.folderPath}/assets/audio/custom_theme.wav')
            .writeAsBytes(wavBytes);
        await File('${proj.folderPath}/assets/fonts/pixel_custom.ttf')
            .writeAsBytes([0, 1, 0, 0]);

        final synced = await storage.syncFolderAssets(proj, decodeImages: false);
        expect(synced, 2);
        expect(proj.audioAssets.any((a) => a.assetPath == 'assets/audio/custom_theme.wav'), true);
        expect(proj.fonts.any((f) => f.assetPath == 'assets/fonts/pixel_custom.ttf'), true);

        // Export standalone HTML & verify layers/fonts included
        final htmlFile = await storage.exportHtmlFile(proj);
        final html = await htmlFile.readAsString();
        expect(html, contains('<!DOCTYPE html>'));
        expect(html, contains('@font-face'));
        expect(html, contains('sceneLocalVars'));
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('UpdateService compares semver accurately and parses APK URLs from GitHub Release JSON', () {
      expect(UpdateService.isNewerVersion('v0.3.0', '0.2.0'), true);
      expect(UpdateService.isNewerVersion('0.2.1', '0.2.0'), true);
      expect(UpdateService.isNewerVersion('v0.2.0', '0.2.0'), false);
      expect(UpdateService.isNewerVersion('v0.1.9', '0.2.0'), false);

      final parsed = UpdateService.parseReleaseJson({
        'tag_name': 'v0.3.0',
        'name': 'PocketForge v0.3.0',
        'body': 'Download: [APK](https://github.com/TheCasualGinas/pocket-forge-studio/raw/apk-releases/PocketForge-Studio-v0.3.0.apk)',
        'assets': [],
        'html_url': 'https://github.com/TheCasualGinas/pocket-forge-studio/releases/tag/v0.3.0',
      });
      expect(parsed, isNotNull);
      expect(parsed!.version, '0.3.0');
      expect(parsed.apkUrl, endsWith('PocketForge-Studio-v0.3.0.apk'));
    });

    test('SceneSizePreset converts Pixels/Tiles accurately and persists custom presets', () async {
      final pxPreset = const SceneSizePreset(
        id: 'p1',
        name: 'Custom 320x180',
        usePixels: true,
        width: 320,
        height: 180,
        tileSize: 16,
      );
      expect(pxPreset.widthTiles, 20);
      expect(pxPreset.heightTiles, 12);

      final tilePreset = const SceneSizePreset(
        id: 'p2',
        name: 'Custom 10x8',
        usePixels: false,
        width: 10,
        height: 8,
        tileSize: 24,
      );
      expect(tilePreset.widthPixels, 240);
      expect(tilePreset.heightPixels, 192);

      final tempDir = await Directory.systemTemp.createTemp('pocket_forge_preset_');
      try {
        final storage = ProjectStorage(baseDirProvider: () async => tempDir);
        await storage.saveCustomScenePresets([pxPreset, tilePreset]);
        final loaded = await storage.loadCustomScenePresets();
        expect(loaded.length, 2);
        expect(loaded[1].tileSize, 24);
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('EditorController supports Undo/Redo, Auto-Save, and Rolling Backup restore', () async {
      final tempDir = await Directory.systemTemp.createTemp('pocket_forge_bak_');
      try {
        final storage = ProjectStorage(baseDirProvider: () async => tempDir);
        final ctrl = EditorController(
          storage: storage,
          enableImageCache: false,
          enableAutoSave: true,
        );
        await ctrl.initialize();
        final origName = ctrl.project!.name;
        await ctrl.saveCurrentProject(forceBackup: true);

        // Mutate with undo snapshot -> Undo -> Redo
        ctrl.pushUndoSnapshot();
        ctrl.project!.name = 'Renamed v0.3';
        ctrl.markDirty();
        expect(ctrl.canUndo, true);

        await ctrl.undo();
        expect(ctrl.project!.name, origName);
        expect(ctrl.canRedo, true);

        await ctrl.redo();
        expect(ctrl.project!.name, 'Renamed v0.3');

        // Wait for debounced auto-save to flush to disk
        await Future<void>.delayed(const Duration(milliseconds: 750));
        expect(ctrl.isSaving, false);
        final reloaded = await storage.loadAllProjects();
        expect(reloaded.first.name, 'Renamed v0.3');

        // Restore original backup snapshot
        final backups = await ctrl.listCurrentProjectBackups();
        expect(backups.isNotEmpty, true);
        final ok = await ctrl.restoreBackup(backups.last);
        expect(ok, true);
        expect(ctrl.project!.name, origName);
        ctrl.dispose();
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('HtmlExporter escapes script closing tags cleanly', () {
      final blank = DemoProjects.createBlankProject(name: 'Test </script> Game');
      final html = HtmlExporter.generateStandaloneHtml(blank);
      expect(html, isNot(contains('</script> Game')));
    });

    test('UpdateService parses latest.json CDN manifest and raw.githubusercontent release links', () {
      final manifest = UpdateService.parseManifestJson({
        'version': '0.3.1',
        'title': 'PocketForge Studio v0.3.1',
        'apkUrl':
            'https://raw.githubusercontent.com/TheCasualGinas/pocket-forge-studio/apk-releases/PocketForge-Studio-v0.3.1.apk',
        'releaseNotes': 'Zero-rate-limit auto-update',
      });
      expect(manifest, isNotNull);
      expect(manifest!.version, '0.3.1');
      expect(manifest.apkUrl, endsWith('PocketForge-Studio-v0.3.1.apk'));
      expect(UpdateService.isNewerVersion(manifest.version, '0.2.0'), true);
      expect(UpdateService.isNewerVersion(manifest.version, '0.3.1'), false);

      final webRelease = UpdateService.parseReleaseJson({
        'tag_name': 'v0.4.0',
        'body': '',
      });
      expect(webRelease, isNotNull);
      expect(webRelease!.version, '0.4.0');
      expect(
        webRelease.apkUrl,
        'https://raw.githubusercontent.com/TheCasualGinas/pocket-forge-studio/apk-releases/PocketForge-Studio-v0.4.0.apk',
      );
    });
  });

  group('UI Widget Tests (Project Hub, Infinite World Canvas, Contextual Docks, New Scene Dialog)', () {
    testWidgets('ProjectHubScreen displays Empty Project, New Project, Divider, and existing projects',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('pocket_forge_hub_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final storage = ProjectStorage(baseDirProvider: () async => tempDir);
      final controller = EditorController(
        storage: storage,
        enableImageCache: false,
        enableAutoSave: false,
      );
      final strings = AppStrings(initialLang: AppLang.vi);
      await tester.runAsync(() => controller.initialize());
      addTearDown(() {
        controller.dispose();
        strings.dispose();
      });

      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: ProjectHubScreen(
            controller: controller,
            strings: strings,
            autoCheckUpdateOnStart: false,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Dự án trống (Empty)'), findsOneWidget);
      expect(find.text('Dự án mới'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
      expect(find.text('Mở trong thư mục'), findsWidgets);
    });

    testWidgets('Minimalist StudioHomeScreen renders single top bar, infinite World Canvas, contextual Scene dock & New Scene popup',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('pocket_forge_ui_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final storage = ProjectStorage(baseDirProvider: () async => tempDir);
      final controller = EditorController(
        storage: storage,
        enableImageCache: false,
        enableAutoSave: false,
      );
      final strings = AppStrings(initialLang: AppLang.vi);
      await tester.runAsync(() => controller.initialize());
      addTearDown(() {
        controller.dispose();
        strings.dispose();
      });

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

      // Main View has single top bar (no NavigationBar clutter!) and infinite WorldCanvasTab
      expect(find.byType(WorldCanvasTab), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);

      // Tap "+" button -> opens streamlined New Scene popup (Name + Genre, inherits Project Resolution)
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(find.text('Tạo Scene mới'), findsOneWidget);
      expect(find.textContaining('Dùng chung độ phân giải Project'), findsOneWidget);

      // Confirm creating the new Scene
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(controller.project!.scenes.length, 5);

      // Contextual Scene dock appears: Map | Object | Events | Genre | Xóa (no per-scene Size button)
      expect(find.text('Map'), findsOneWidget);
      expect(find.text('Object'), findsOneWidget);
      expect(find.text('Events'), findsOneWidget);
      expect(find.text('Cỡ'), findsNothing);
      expect(find.text('Xóa'), findsOneWidget);

      // Delete the newly created Scene via the contextual dock "Xóa" button
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(find.text('Xóa Scene'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();
      expect(controller.project!.scenes.length, 4);
      expect(find.byType(SnackBar), findsNothing);

      // Open Project Settings via top menu -> change Project Resolution to smaller PICO-8 (128x128) -> requires shrink confirmation!
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dự án & Export'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Độ phân giải Project'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu Preset'), findsOneWidget);
      await tester.tap(find.text('PICO-8 (128×128)'));
      await tester.pump();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      // Must show shrink warning confirmation dialog!
      expect(find.text('Cảnh báo thu hẹp kích cỡ'), findsOneWidget);
      await tester.tap(find.text('Vẫn thu hẹp'));
      await tester.pumpAndSettle();
      expect(controller.project!.resolutionWidth, 128);
      expect(controller.project!.resolutionHeight, 128);
      expect(controller.project!.tileSize, 8);
      expect(controller.project!.scenes.first.widthTiles, 16);
      expect(controller.project!.scenes.first.heightTiles, 16);

      // Return to World Canvas, open Scene in Navigate mode (default), verify Right Scene Tree, Player Inspector, Collisions, Camera & Paint mode
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(find.text(controller.project!.scenes.first.name));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Object'));
      await tester.pumpAndSettle();

      // Default Navigate mode shows bottom Select/Player/Actor/Trigger/Collision/Camera tools
      expect(find.text('Điều hướng'), findsOneWidget);
      expect(find.text('Vẽ Map'), findsOneWidget);
      expect(find.text('Player'), findsOneWidget);
      expect(find.text('Collision'), findsOneWidget);

      // Open Right-Side Collapsible Scene Tree Drawer -> shows Layers + special Player + Camera2D
      await tester.tap(find.byIcon(Icons.layers));
      await tester.pumpAndSettle();
      expect(find.text('Cây Layer & Object'), findsOneWidget);
      expect(find.text('Camera2D'), findsOneWidget);
      // Close drawer
      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.pumpAndSettle();

      // Open Collision tray -> verify Rect/Circle/Slope/Triangle shapes and NO Ladder/Hazard
      await tester.tap(find.text('Collision'));
      await tester.pumpAndSettle();
      expect(find.text('Chữ nhật'), findsOneWidget);
      expect(find.text('Tròn'), findsOneWidget);
      expect(find.text('Dốc /'), findsOneWidget);
      expect(find.text('Tam giác △'), findsOneWidget);
      expect(find.text('Cầu thang'), findsNothing);

      // Open Camera tray -> verify ONLY 2 options (Follow Player & Static X, Y)
      await tester.tap(find.text('Camera'));
      await tester.pumpAndSettle();
      expect(find.text('Bám theo nhân vật'), findsOneWidget);
      expect(find.text('Static (Tọa độ X, Y)'), findsOneWidget);
      expect(find.text('Bám theo Actor'), findsNothing);

      // Open Player Inspector sheet
      await tester.tap(find.text('Player'));
      await tester.pumpAndSettle();
      expect(find.text('Cấu hình Player'), findsOneWidget);
      expect(find.text('Collision (Va chạm)'), findsOneWidget);
      Navigator.of(tester.element(find.text('Cấu hình Player'))).pop();
      await tester.pumpAndSettle();

      // Switch to dedicated Paint Mode (Vẽ Map) and test Landscape zero overflow
      await tester.tap(find.text('Vẽ Map'));
      await tester.pumpAndSettle();
      expect(find.text('Tileset'), findsOneWidget);
      tester.view.physicalSize = const Size(892, 412);
      await tester.pump();
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    });

    test('CollisionShape2D (circle, slope, custom playerCollider) physics & JSON roundtrip', () {
      final proj = DemoProjects.createEmptyProject(name: 'Physics Shapes');
      proj.playerStartX = 2;
      proj.playerStartY = 2;
      proj.playerCollider = EntityCollider(
        enabled: true,
        shape: CollisionShapeKind.rect,
        width: 10,
        height: 10,
      );
      final sc = proj.scenes.first;
      // Place a Circle collision directly to the right of Player (tile 3, 2)
      sc.collisionShapes.add(
        SceneCollisionZone(
          id: 'col_circle_1',
          shape: CollisionShapeKind.circle,
          x: 48,
          y: 32,
          width: 16,
          height: 16,
        ),
      );
      // JSON roundtrip preserves playerCollider and collisionShapes
      final round = GameProject.fromJsonString(proj.toPrettyJson());
      expect(round.playerCollider.width, 10);
      expect(round.scenes.first.collisionShapes.length, 1);
      expect(round.scenes.first.collisionShapes.first.shape, CollisionShapeKind.circle);

      // Runtime blocks Player from walking through the Circle collision
      final rt = GameRuntime(project: round);
      rt.inputRight = true;
      for (int i = 0; i < 40; i++) {
        rt.update(1 / 60);
      }
      expect(rt.playerX, lessThan(48.0));

      // Disabling playerCollider lets Player walk straight through
      round.playerCollider.enabled = false;
      for (int i = 0; i < 40; i++) {
        rt.update(1 / 60);
      }
      expect(rt.playerX, greaterThan(48.0));
    });
  });
}
