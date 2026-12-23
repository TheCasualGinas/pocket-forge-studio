import 'dart:convert';
import 'package:pocket_forge/models/collision_shape.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/game_variable.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

export 'package:pocket_forge/models/collision_shape.dart';
export 'package:pocket_forge/models/game_variable.dart';

class HudConfig {
  bool showHp;
  bool showScore;
  String scoreVariable;

  HudConfig({
    this.showHp = true,
    this.showScore = true,
    this.scoreVariable = 'coins',
  });

  Map<String, dynamic> toJson() => {
        'showHp': showHp,
        'showScore': showScore,
        'scoreVariable': scoreVariable,
      };

  factory HudConfig.fromJson(Map<String, dynamic> json) => HudConfig(
        showHp: json['showHp'] as bool? ?? true,
        showScore: json['showScore'] as bool? ?? true,
        scoreVariable: json['scoreVariable'] as String? ?? 'coins',
      );

  HudConfig clone() => HudConfig(
        showHp: showHp,
        showScore: showScore,
        scoreVariable: scoreVariable,
      );
}

class GameProject {
  static const int currentSchemaVersion = 2;

  int schemaVersion;
  String id;
  String name;
  int updatedAtMs;
  int resolutionWidth;
  int resolutionHeight;
  int tileSize;
  List<int> palette;
  String startSceneId;
  String playerSpriteId;
  String playerDefaultAnim;
  EntityCollider playerCollider;
  int playerStartX;
  int playerStartY;
  int playerMaxHp;
  HudConfig hud;
  String defaultFontId;
  List<GameVariable> variables; // Global variables
  List<SpriteAsset> sprites;
  List<TilesetAsset> tilesets;
  List<AudioAsset> audioAssets;
  List<FontAsset> fonts;
  List<GameScene> scenes;

  /// Runtime path on disk (e.g. /storage/emulated/0/PocketForge/my_game). Not serialized.
  String? folderPath;

  GameProject({
    this.schemaVersion = currentSchemaVersion,
    required this.id,
    required this.name,
    int? updatedAtMs,
    this.resolutionWidth = 256,
    this.resolutionHeight = 144,
    this.tileSize = 16,
    List<int>? palette,
    required this.startSceneId,
    required this.playerSpriteId,
    this.playerDefaultAnim = 'idle_down',
    EntityCollider? playerCollider,
    this.playerStartX = 2,
    this.playerStartY = 2,
    this.playerMaxHp = 5,
    HudConfig? hud,
    this.defaultFontId = 'font_unifont',
    List<GameVariable>? variables,
    List<SpriteAsset>? sprites,
    List<TilesetAsset>? tilesets,
    List<AudioAsset>? audioAssets,
    List<FontAsset>? fonts,
    List<GameScene>? scenes,
    this.folderPath,
  })  : updatedAtMs = updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
        palette = palette ?? List<int>.from(RetroPalette.default32),
        playerCollider = playerCollider ?? EntityCollider(),
        hud = hud ?? HudConfig(),
        variables = variables ?? [],
        sprites = sprites ?? [],
        tilesets = tilesets ?? [],
        audioAssets = audioAssets ?? [],
        fonts = fonts != null && fonts.isNotEmpty
            ? fonts
            : FontAsset.builtinDefaults(),
        scenes = scenes ?? [];

  GameScene? findScene(String id) {
    for (final s in scenes) {
      if (s.id == id) return s;
    }
    return scenes.isNotEmpty ? scenes.first : null;
  }

  SpriteAsset? findSprite(String id) {
    for (final s in sprites) {
      if (s.id == id) return s;
    }
    return sprites.isNotEmpty ? sprites.first : null;
  }

  TilesetAsset? findTileset(String id) {
    for (final t in tilesets) {
      if (t.id == id) return t;
    }
    return tilesets.isNotEmpty ? tilesets.first : null;
  }

  AudioAsset? findAudio(String id) {
    for (final a in audioAssets) {
      if (a.id == id) return a;
    }
    return null;
  }

  FontAsset resolveDefaultFont() {
    for (final f in fonts) {
      if (f.id == defaultFontId) return f;
    }
    return fonts.isNotEmpty ? fonts.first : FontAsset.builtinDefaults().first;
  }

  Map<String, dynamic> toJson() => {
        'version': currentSchemaVersion,
        'id': id,
        'name': name,
        'updatedAtMs': updatedAtMs,
        'resolutionWidth': resolutionWidth,
        'resolutionHeight': resolutionHeight,
        'tileSize': tileSize,
        'palette': palette,
        'startSceneId': startSceneId,
        'playerSpriteId': playerSpriteId,
        'playerDefaultAnim': playerDefaultAnim,
        'playerCollider': playerCollider.toJson(),
        'playerStartX': playerStartX,
        'playerStartY': playerStartY,
        'playerMaxHp': playerMaxHp,
        'hud': hud.toJson(),
        'defaultFontId': defaultFontId,
        'variables': variables.map((v) => v.toJson()).toList(),
        'sprites': sprites.map((s) => s.toJson()).toList(),
        'tilesets': tilesets.map((t) => t.toJson()).toList(),
        'audioAssets': audioAssets.map((a) => a.toJson()).toList(),
        'fonts': fonts.map((f) => f.toJson()).toList(),
        'scenes': scenes.map((s) => s.toJson()).toList(),
      };

  /// Safely loads and migrates v1 -> v2 projects without losing any data.
  factory GameProject.fromJson(Map<String, dynamic> json) {
    final parsedHud = json['hud'] != null
        ? HudConfig.fromJson(json['hud'] as Map<String, dynamic>)
        : HudConfig();

    final rawScenes = json['scenes'] as List<dynamic>? ?? [];
    final scenes = <GameScene>[];
    for (int i = 0; i < rawScenes.length; i++) {
      final sc = GameScene.fromJson(
        rawScenes[i] as Map<String, dynamic>,
        indexFallback: i,
      );
      sc.ensureLayers(scoreVar: parsedHud.scoreVariable);
      scenes.add(sc);
    }

    final parsedFonts = (json['fonts'] as List<dynamic>? ?? [])
        .map((f) => FontAsset.fromJson(f as Map<String, dynamic>))
        .toList();
    // Ensure built-in universal Unicode fonts are always present on migration
    for (final builtin in FontAsset.builtinDefaults()) {
      if (!parsedFonts.any((f) => f.id == builtin.id)) {
        parsedFonts.insert(0, builtin);
      }
    }

    return GameProject(
      schemaVersion: (json['version'] as num?)?.toInt() ?? 1,
      id: json['id'] as String? ?? 'proj_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Untitled Game',
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      resolutionWidth: (json['resolutionWidth'] as num?)?.toInt() ?? 256,
      resolutionHeight: (json['resolutionHeight'] as num?)?.toInt() ?? 144,
      tileSize: (json['tileSize'] as num?)?.toInt() ?? 16,
      palette: (json['palette'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          List<int>.from(RetroPalette.default32),
      startSceneId: json['startSceneId'] as String? ??
          (scenes.isNotEmpty ? scenes.first.id : 'scene_1'),
      playerSpriteId: json['playerSpriteId'] as String? ?? 'spr_hero',
      playerDefaultAnim: json['playerDefaultAnim'] as String? ?? 'idle_down',
      playerCollider: EntityCollider.fromJson(
        json['playerCollider'] as Map<String, dynamic>?,
      ),
      playerStartX: (json['playerStartX'] as num?)?.toInt() ?? 2,
      playerStartY: (json['playerStartY'] as num?)?.toInt() ?? 2,
      playerMaxHp: (json['playerMaxHp'] as num?)?.toInt() ?? 5,
      hud: parsedHud,
      defaultFontId: json['defaultFontId'] as String? ?? 'font_unifont',
      variables: (json['variables'] as List<dynamic>? ?? [])
          .map((v) => GameVariable.fromJson(v as Map<String, dynamic>))
          .toList(),
      sprites: (json['sprites'] as List<dynamic>? ?? [])
          .map((s) => SpriteAsset.fromJson(s as Map<String, dynamic>))
          .toList(),
      tilesets: (json['tilesets'] as List<dynamic>? ?? [])
          .map((t) => TilesetAsset.fromJson(t as Map<String, dynamic>))
          .toList(),
      audioAssets: (json['audioAssets'] as List<dynamic>? ?? [])
          .map((a) => AudioAsset.fromJson(a as Map<String, dynamic>))
          .toList(),
      fonts: parsedFonts,
      scenes: scenes,
    );
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  static GameProject fromJsonString(String raw) =>
      GameProject.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  GameProject clone() {
    final copy = GameProject.fromJson(
      jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>,
    );
    copy.folderPath = folderPath;
    return copy;
  }
}
