import 'dart:convert';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

class GameVariable {
  String name;
  int initialValue;
  bool isFlag;

  GameVariable({
    required this.name,
    this.initialValue = 0,
    this.isFlag = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'initialValue': initialValue,
        'isFlag': isFlag,
      };

  factory GameVariable.fromJson(Map<String, dynamic> json) => GameVariable(
        name: json['name'] as String? ?? 'var',
        initialValue: (json['initialValue'] as num?)?.toInt() ?? 0,
        isFlag: json['isFlag'] as bool? ?? false,
      );

  GameVariable clone() => GameVariable(
        name: name,
        initialValue: initialValue,
        isFlag: isFlag,
      );
}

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
  String id;
  String name;
  int updatedAtMs;
  int resolutionWidth; // 256 or 320
  int resolutionHeight; // 144 or 180
  int tileSize; // 16 or 8
  List<int> palette;
  String startSceneId;
  String playerSpriteId;
  int playerStartX;
  int playerStartY;
  int playerMaxHp;
  HudConfig hud;
  List<GameVariable> variables;
  List<SpriteAsset> sprites;
  List<TilesetAsset> tilesets;
  List<AudioAsset> audioAssets;
  List<GameScene> scenes;

  GameProject({
    required this.id,
    required this.name,
    int? updatedAtMs,
    this.resolutionWidth = 256,
    this.resolutionHeight = 144,
    this.tileSize = 16,
    List<int>? palette,
    required this.startSceneId,
    required this.playerSpriteId,
    this.playerStartX = 2,
    this.playerStartY = 2,
    this.playerMaxHp = 5,
    HudConfig? hud,
    List<GameVariable>? variables,
    List<SpriteAsset>? sprites,
    List<TilesetAsset>? tilesets,
    List<AudioAsset>? audioAssets,
    List<GameScene>? scenes,
  })  : updatedAtMs = updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
        palette = palette ?? List<int>.from(RetroPalette.default32),
        hud = hud ?? HudConfig(),
        variables = variables ?? [],
        sprites = sprites ?? [],
        tilesets = tilesets ?? [],
        audioAssets = audioAssets ?? [],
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

  Map<String, dynamic> toJson() => {
        'version': 1,
        'id': id,
        'name': name,
        'updatedAtMs': updatedAtMs,
        'resolutionWidth': resolutionWidth,
        'resolutionHeight': resolutionHeight,
        'tileSize': tileSize,
        'palette': palette,
        'startSceneId': startSceneId,
        'playerSpriteId': playerSpriteId,
        'playerStartX': playerStartX,
        'playerStartY': playerStartY,
        'playerMaxHp': playerMaxHp,
        'hud': hud.toJson(),
        'variables': variables.map((v) => v.toJson()).toList(),
        'sprites': sprites.map((s) => s.toJson()).toList(),
        'tilesets': tilesets.map((t) => t.toJson()).toList(),
        'audioAssets': audioAssets.map((a) => a.toJson()).toList(),
        'scenes': scenes.map((s) => s.toJson()).toList(),
      };

  factory GameProject.fromJson(Map<String, dynamic> json) => GameProject(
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
        startSceneId: json['startSceneId'] as String? ?? 'scene_1',
        playerSpriteId: json['playerSpriteId'] as String? ?? 'spr_hero',
        playerStartX: (json['playerStartX'] as num?)?.toInt() ?? 2,
        playerStartY: (json['playerStartY'] as num?)?.toInt() ?? 2,
        playerMaxHp: (json['playerMaxHp'] as num?)?.toInt() ?? 5,
        hud: json['hud'] != null
            ? HudConfig.fromJson(json['hud'] as Map<String, dynamic>)
            : HudConfig(),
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
        scenes: (json['scenes'] as List<dynamic>? ?? [])
            .map((s) => GameScene.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  static GameProject fromJsonString(String raw) =>
      GameProject.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  GameProject clone() => GameProject.fromJson(
        jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>,
      );
}
