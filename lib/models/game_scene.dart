import 'package:pocket_forge/models/collision_shape.dart';
import 'package:pocket_forge/models/game_event.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_variable.dart';

export 'package:pocket_forge/models/collision_shape.dart';

enum SceneType {
  topDown,
  platformer,
  adventure,
  pointAndClick,
  custom,
}

enum MovementMode {
  fourDir,
  sideScroll,
  none,
}

enum CameraMode {
  followPlayer,
  fixedPoint,
  followActor,
}

enum ActorBehavior {
  none,
  patrolHorizontal,
  patrolVertical,
  wander,
  chasePlayer,
}

/// Collision tile values.
class CollisionType {
  static const int none = 0;
  static const int solid = 1;
  static const int ladder = 2;
  static const int hazard = 3;
  static const int oneWay = 4;
}

/// Extensible scene mechanics allowing built-in genres AND custom hybrid genres.
class SceneMechanics {
  MovementMode movementMode;
  double gravity;
  double moveSpeed;
  double jumpForce;
  bool allowAttack;
  bool allowTapInteract;
  String? projectileSpriteId;
  double projectileSpeed;

  SceneMechanics({
    this.movementMode = MovementMode.fourDir,
    this.gravity = 0,
    this.moveSpeed = 72,
    this.jumpForce = 185,
    this.allowAttack = false,
    this.allowTapInteract = false,
    this.projectileSpriteId,
    this.projectileSpeed = 140,
  });

  factory SceneMechanics.forSceneType(SceneType type, {String? projectileSpriteId}) {
    switch (type) {
      case SceneType.topDown:
        return SceneMechanics(
          movementMode: MovementMode.fourDir,
          gravity: 0,
          moveSpeed: 72,
          jumpForce: 0,
          allowAttack: false,
          allowTapInteract: true,
          projectileSpriteId: projectileSpriteId,
        );
      case SceneType.platformer:
        return SceneMechanics(
          movementMode: MovementMode.sideScroll,
          gravity: 480,
          moveSpeed: 76,
          jumpForce: 190,
          allowAttack: false,
          allowTapInteract: false,
          projectileSpriteId: projectileSpriteId,
        );
      case SceneType.adventure:
        return SceneMechanics(
          movementMode: MovementMode.fourDir,
          gravity: 0,
          moveSpeed: 78,
          jumpForce: 0,
          allowAttack: true,
          allowTapInteract: true,
          projectileSpriteId: projectileSpriteId,
          projectileSpeed: 145,
        );
      case SceneType.pointAndClick:
        return SceneMechanics(
          movementMode: MovementMode.none,
          gravity: 0,
          moveSpeed: 0,
          jumpForce: 0,
          allowAttack: false,
          allowTapInteract: true,
          projectileSpriteId: projectileSpriteId,
        );
      case SceneType.custom:
        return SceneMechanics(
          movementMode: MovementMode.fourDir,
          gravity: 0,
          moveSpeed: 72,
          jumpForce: 185,
          allowAttack: true,
          allowTapInteract: true,
          projectileSpriteId: projectileSpriteId,
        );
    }
  }

  Map<String, dynamic> toJson() => {
        'movementMode': movementMode.name,
        'gravity': gravity,
        'moveSpeed': moveSpeed,
        'jumpForce': jumpForce,
        'allowAttack': allowAttack,
        'allowTapInteract': allowTapInteract,
        'projectileSpriteId': projectileSpriteId,
        'projectileSpeed': projectileSpeed,
      };

  factory SceneMechanics.fromJson(Map<String, dynamic> json) => SceneMechanics(
        movementMode: MovementMode.values.firstWhere(
          (e) => e.name == (json['movementMode'] as String? ?? 'fourDir'),
          orElse: () => MovementMode.fourDir,
        ),
        gravity: (json['gravity'] as num?)?.toDouble() ?? 0,
        moveSpeed: (json['moveSpeed'] as num?)?.toDouble() ?? 72,
        jumpForce: (json['jumpForce'] as num?)?.toDouble() ?? 185,
        allowAttack: json['allowAttack'] as bool? ?? false,
        allowTapInteract: json['allowTapInteract'] as bool? ?? false,
        projectileSpriteId: json['projectileSpriteId'] as String?,
        projectileSpeed: (json['projectileSpeed'] as num?)?.toDouble() ?? 140,
      );

  SceneMechanics clone() => SceneMechanics(
        movementMode: movementMode,
        gravity: gravity,
        moveSpeed: moveSpeed,
        jumpForce: jumpForce,
        allowAttack: allowAttack,
        allowTapInteract: allowTapInteract,
        projectileSpriteId: projectileSpriteId,
        projectileSpeed: projectileSpeed,
      );
}

/// Camera configuration supporting follow player, fixed coordinate anchor, actor follow, and zoom.
class SceneCameraConfig {
  CameraMode mode;
  double fixedX; // in tiles
  double fixedY; // in tiles
  String? targetActorId;
  double zoom; // 0.5x to 3.0x
  bool clampToBounds;

  SceneCameraConfig({
    this.mode = CameraMode.followPlayer,
    this.fixedX = 8,
    this.fixedY = 5,
    this.targetActorId,
    this.zoom = 1.0,
    this.clampToBounds = true,
  });

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'fixedX': fixedX,
        'fixedY': fixedY,
        'targetActorId': targetActorId,
        'zoom': zoom,
        'clampToBounds': clampToBounds,
      };

  factory SceneCameraConfig.fromJson(Map<String, dynamic> json) =>
      SceneCameraConfig(
        mode: CameraMode.values.firstWhere(
          (e) => e.name == (json['mode'] as String? ?? 'followPlayer'),
          orElse: () => CameraMode.followPlayer,
        ),
        fixedX: (json['fixedX'] as num?)?.toDouble() ?? 8,
        fixedY: (json['fixedY'] as num?)?.toDouble() ?? 5,
        targetActorId: json['targetActorId'] as String?,
        zoom: ((json['zoom'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0),
        clampToBounds: json['clampToBounds'] as bool? ?? true,
      );

  SceneCameraConfig clone() => SceneCameraConfig(
        mode: mode,
        fixedX: fixedX,
        fixedY: fixedY,
        targetActorId: targetActorId,
        zoom: zoom,
        clampToBounds: clampToBounds,
      );
}

class GameActor {
  String id;
  String name;
  String spriteId;
  int x; // tile X
  int y; // tile Y
  String facing; // down, up, left, right
  bool solid;
  EntityCollider collider;
  bool visible;
  bool isEnemy;
  int maxHp;
  int contactDamage;
  ActorBehavior behavior;
  double behaviorSpeed;
  int behaviorRange;

  /// GB Studio-style local variables scoped to this Actor (reset when leaving scene).
  List<GameVariable> localVariables;

  List<GameEvent> onInitEvents;
  List<GameEvent> onInteractEvents;
  List<GameEvent> onTouchEvents;
  List<GameEvent> onHitEvents;
  List<GameEvent> onDefeatEvents;
  List<GameEvent> onUpdateEvents;

  GameActor({
    required this.id,
    required this.name,
    required this.spriteId,
    required this.x,
    required this.y,
    this.facing = 'down',
    this.solid = true,
    EntityCollider? collider,
    this.visible = true,
    this.isEnemy = false,
    this.maxHp = 3,
    this.contactDamage = 0,
    this.behavior = ActorBehavior.none,
    this.behaviorSpeed = 32,
    this.behaviorRange = 4,
    List<GameVariable>? localVariables,
    List<GameEvent>? onInitEvents,
    List<GameEvent>? onInteractEvents,
    List<GameEvent>? onTouchEvents,
    List<GameEvent>? onHitEvents,
    List<GameEvent>? onDefeatEvents,
    List<GameEvent>? onUpdateEvents,
  })  : collider = collider ?? EntityCollider(enabled: solid),
        localVariables = localVariables ?? GameVariable.defaultLocalSet(),
        onInitEvents = onInitEvents ?? [],
        onInteractEvents = onInteractEvents ?? [],
        onTouchEvents = onTouchEvents ?? [],
        onHitEvents = onHitEvents ?? [],
        onDefeatEvents = onDefeatEvents ?? [],
        onUpdateEvents = onUpdateEvents ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'spriteId': spriteId,
        'x': x,
        'y': y,
        'facing': facing,
        'solid': solid,
        'collider': collider.toJson(),
        'visible': visible,
        'isEnemy': isEnemy,
        'maxHp': maxHp,
        'contactDamage': contactDamage,
        'behavior': behavior.name,
        'behaviorSpeed': behaviorSpeed,
        'behaviorRange': behaviorRange,
        'localVariables': localVariables.map((v) => v.toJson()).toList(),
        'onInitEvents': onInitEvents.map((e) => e.toJson()).toList(),
        'onInteractEvents': onInteractEvents.map((e) => e.toJson()).toList(),
        'onTouchEvents': onTouchEvents.map((e) => e.toJson()).toList(),
        'onHitEvents': onHitEvents.map((e) => e.toJson()).toList(),
        'onDefeatEvents': onDefeatEvents.map((e) => e.toJson()).toList(),
        'onUpdateEvents': onUpdateEvents.map((e) => e.toJson()).toList(),
      };

  factory GameActor.fromJson(Map<String, dynamic> json) {
    final isSolid = json['solid'] as bool? ?? true;
    final parsedCollider = json['collider'] != null
        ? EntityCollider.fromJson(json['collider'] as Map<String, dynamic>)
        : EntityCollider(enabled: isSolid);
    return GameActor(
      id: json['id'] as String? ?? 'actor_0',
      name: json['name'] as String? ?? 'Actor',
      spriteId: json['spriteId'] as String? ?? '',
      x: (json['x'] as num?)?.toInt() ?? 1,
      y: (json['y'] as num?)?.toInt() ?? 1,
      facing: json['facing'] as String? ?? 'down',
      solid: isSolid,
      collider: parsedCollider,
      visible: json['visible'] as bool? ?? true,
      isEnemy: json['isEnemy'] as bool? ?? false,
      maxHp: (json['maxHp'] as num?)?.toInt() ?? 3,
      contactDamage: (json['contactDamage'] as num?)?.toInt() ?? 0,
      behavior: ActorBehavior.values.firstWhere(
        (e) => e.name == (json['behavior'] as String? ?? 'none'),
        orElse: () => ActorBehavior.none,
      ),
      behaviorSpeed: (json['behaviorSpeed'] as num?)?.toDouble() ?? 32,
      behaviorRange: (json['behaviorRange'] as num?)?.toInt() ?? 4,
      localVariables: json['localVariables'] != null
          ? (json['localVariables'] as List<dynamic>)
              .map((v) => GameVariable.fromJson(v as Map<String, dynamic>))
              .toList()
          : GameVariable.defaultLocalSet(),
      onInitEvents: _parseEvents(json['onInitEvents']),
      onInteractEvents: _parseEvents(json['onInteractEvents']),
      onTouchEvents: _parseEvents(json['onTouchEvents']),
      onHitEvents: _parseEvents(json['onHitEvents']),
      onDefeatEvents: _parseEvents(json['onDefeatEvents']),
      onUpdateEvents: _parseEvents(json['onUpdateEvents']),
    );
  }

  GameActor clone() => GameActor(
        id: id,
        name: name,
        spriteId: spriteId,
        x: x,
        y: y,
        facing: facing,
        solid: solid,
        collider: collider.clone(),
        visible: visible,
        isEnemy: isEnemy,
        maxHp: maxHp,
        contactDamage: contactDamage,
        behavior: behavior,
        behaviorSpeed: behaviorSpeed,
        behaviorRange: behaviorRange,
        localVariables: localVariables.map((v) => v.clone()).toList(),
        onInitEvents: onInitEvents.map((e) => e.clone()).toList(),
        onInteractEvents: onInteractEvents.map((e) => e.clone()).toList(),
        onTouchEvents: onTouchEvents.map((e) => e.clone()).toList(),
        onHitEvents: onHitEvents.map((e) => e.clone()).toList(),
        onDefeatEvents: onDefeatEvents.map((e) => e.clone()).toList(),
        onUpdateEvents: onUpdateEvents.map((e) => e.clone()).toList(),
      );
}

class GameTrigger {
  String id;
  String name;
  int x;
  int y;
  int width;
  int height;
  List<GameVariable> localVariables;
  List<GameEvent> onEnterEvents;

  GameTrigger({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    this.width = 1,
    this.height = 1,
    List<GameVariable>? localVariables,
    List<GameEvent>? onEnterEvents,
  })  : localVariables = localVariables ?? GameVariable.defaultLocalSet(),
        onEnterEvents = onEnterEvents ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'localVariables': localVariables.map((v) => v.toJson()).toList(),
        'onEnterEvents': onEnterEvents.map((e) => e.toJson()).toList(),
      };

  factory GameTrigger.fromJson(Map<String, dynamic> json) => GameTrigger(
        id: json['id'] as String? ?? 'trig_0',
        name: json['name'] as String? ?? 'Trigger',
        x: (json['x'] as num?)?.toInt() ?? 0,
        y: (json['y'] as num?)?.toInt() ?? 0,
        width: (json['width'] as num?)?.toInt() ?? 1,
        height: (json['height'] as num?)?.toInt() ?? 1,
        localVariables: json['localVariables'] != null
            ? (json['localVariables'] as List<dynamic>)
                .map((v) => GameVariable.fromJson(v as Map<String, dynamic>))
                .toList()
            : GameVariable.defaultLocalSet(),
        onEnterEvents: _parseEvents(json['onEnterEvents']),
      );

  GameTrigger clone() => GameTrigger(
        id: id,
        name: name,
        x: x,
        y: y,
        width: width,
        height: height,
        localVariables: localVariables.map((v) => v.clone()).toList(),
        onEnterEvents: onEnterEvents.map((e) => e.clone()).toList(),
      );
}

class GameScene {
  String id;
  String name;
  double worldX; // Position on GB Studio-style infinite World Canvas
  double worldY;
  int widthTiles;
  int heightTiles;
  int? tileSize; // Optional per-scene tile pixel size (e.g. 8, 16, 24, 32); falls back to project.tileSize
  String tilesetId;
  int backgroundColorIndex;
  String? backgroundPngBase64;
  List<int> tiles; // Legacy primary tile buffer (kept synced with primary tile layer)
  List<int> collisions;
  List<SceneCollisionZone> collisionShapes;
  List<SceneLayer> layers;
  SceneType sceneType;
  SceneMechanics mechanics;
  SceneCameraConfig camera;
  List<GameVariable> localVariables;
  List<GameActor> actors;
  List<GameTrigger> triggers;
  List<GameEvent> onInitEvents;
  List<GameEvent> onUpdateEvents;
  List<GameEvent> onButtonEvents;

  GameScene({
    required this.id,
    required this.name,
    this.worldX = 80,
    this.worldY = 80,
    this.widthTiles = 20,
    this.heightTiles = 12,
    this.tileSize,
    required this.tilesetId,
    this.backgroundColorIndex = 0,
    this.backgroundPngBase64,
    List<int>? tiles,
    List<int>? collisions,
    List<SceneCollisionZone>? collisionShapes,
    List<SceneLayer>? layers,
    this.sceneType = SceneType.topDown,
    SceneMechanics? mechanics,
    SceneCameraConfig? camera,
    List<GameVariable>? localVariables,
    List<GameActor>? actors,
    List<GameTrigger>? triggers,
    List<GameEvent>? onInitEvents,
    List<GameEvent>? onUpdateEvents,
    List<GameEvent>? onButtonEvents,
  })  : tiles = tiles ?? List<int>.filled(widthTiles * heightTiles, 0),
        collisions = collisions ?? List<int>.filled(widthTiles * heightTiles, 0),
        collisionShapes = collisionShapes ?? [],
        layers = layers ?? [],
        mechanics = mechanics ?? SceneMechanics.forSceneType(sceneType),
        camera = camera ?? SceneCameraConfig(),
        localVariables = localVariables ?? GameVariable.defaultLocalSet(),
        actors = actors ?? [],
        triggers = triggers ?? [],
        onInitEvents = onInitEvents ?? [],
        onUpdateEvents = onUpdateEvents ?? [],
        onButtonEvents = onButtonEvents ?? [] {
    ensureLayers();
  }

  /// Ensures the scene always has a valid layer stack (migrating v1 tiles & bg seamlessly).
  void ensureLayers({String scoreVar = 'coins'}) {
    if (layers.isEmpty) {
      layers = SceneLayer.createDefaultStack(
        widthTiles: widthTiles,
        heightTiles: heightTiles,
        groundTiles: tiles,
        backgroundPngBase64: backgroundPngBase64,
        scoreVar: scoreVar,
      );
    }
    // Sync legacy tiles buffer with primary tile layer
    final primary = primaryTileLayer;
    if (primary != null && primary.tiles.length == widthTiles * heightTiles) {
      tiles = primary.tiles;
    }
  }

  SceneLayer? get primaryTileLayer {
    for (final l in layers) {
      if (l.type == SceneLayerType.tile) return l;
    }
    return null;
  }

  SceneLayer? findLayer(String id) {
    for (final l in layers) {
      if (l.id == id) return l;
    }
    return null;
  }

  int tileAt(int x, int y, {String? layerId}) {
    final layer = layerId != null ? findLayer(layerId) : primaryTileLayer;
    if (layer != null && layer.isTileBased) {
      return layer.tileAt(x, y, widthTiles, heightTiles);
    }
    if (x < 0 || y < 0 || x >= widthTiles || y >= heightTiles) return -1;
    return tiles[y * widthTiles + x];
  }

  void setTile(int x, int y, int tileIndex, {String? layerId}) {
    final layer = layerId != null ? findLayer(layerId) : primaryTileLayer;
    if (layer != null && layer.isTileBased) {
      layer.setTile(x, y, widthTiles, heightTiles, tileIndex);
      if (layer == primaryTileLayer) {
        tiles = layer.tiles;
      }
      return;
    }
    if (x < 0 || y < 0 || x >= widthTiles || y >= heightTiles) return;
    tiles[y * widthTiles + x] = tileIndex;
  }

  int collisionAt(int x, int y) {
    if (x < 0 || y < 0 || x >= widthTiles || y >= heightTiles) {
      return CollisionType.solid;
    }
    return collisions[y * widthTiles + x];
  }

  void setCollision(int x, int y, int value) {
    if (x < 0 || y < 0 || x >= widthTiles || y >= heightTiles) return;
    collisions[y * widthTiles + x] = value;
  }

  /// Safely resizes every tile/foreground layer and collision grid while preserving existing tiles.
  void resize(int newWidth, int newHeight) {
    final oldW = widthTiles;
    final oldH = heightTiles;
    final w = newWidth.clamp(8, 80);
    final h = newHeight.clamp(6, 80);

    for (final l in layers) {
      if (l.isTileBased) {
        l.resizeTiles(oldW, oldH, w, h, fill: l == primaryTileLayer ? 0 : -1);
      }
    }

    final nextCols = List<int>.filled(w * h, 0);
    for (int y = 0; y < h && y < oldH; y++) {
      for (int x = 0; x < w && x < oldW; x++) {
        nextCols[y * w + x] = collisions[y * oldW + x];
      }
    }

    widthTiles = w;
    heightTiles = h;
    collisions = nextCols;
    tiles = primaryTileLayer?.tiles ?? List<int>.filled(w * h, 0);

    for (final a in actors) {
      a.x = a.x.clamp(0, w - 1);
      a.y = a.y.clamp(0, h - 1);
    }
    for (final t in triggers) {
      t.x = t.x.clamp(0, w - 1);
      t.y = t.y.clamp(0, h - 1);
    }
  }

  /// Collects all destination sceneIds referenced by ChangeScene events in this scene
  /// (used to draw GB Studio-style connection arrows on the World Canvas!).
  Set<String> linkedSceneIds() {
    final result = <String>{};
    void scan(List<GameEvent> list) {
      for (final ev in list) {
        if (ev.type == GameEventType.changeScene) {
          final target = (ev.params['sceneId'] ?? '').toString();
          if (target.isNotEmpty && target != id) result.add(target);
        }
        scan(ev.thenEvents);
        scan(ev.elseEvents);
        for (final c in ev.choices) {
          scan(c.events);
        }
      }
    }

    scan(onInitEvents);
    scan(onUpdateEvents);
    scan(onButtonEvents);
    for (final a in actors) {
      scan(a.onInitEvents);
      scan(a.onInteractEvents);
      scan(a.onTouchEvents);
      scan(a.onHitEvents);
      scan(a.onDefeatEvents);
      scan(a.onUpdateEvents);
    }
    for (final t in triggers) {
      scan(t.onEnterEvents);
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'worldX': worldX,
        'worldY': worldY,
        'widthTiles': widthTiles,
        'heightTiles': heightTiles,
        'tileSize': tileSize,
        'tilesetId': tilesetId,
        'backgroundColorIndex': backgroundColorIndex,
        'backgroundPngBase64': backgroundPngBase64,
        'tiles': primaryTileLayer?.tiles ?? tiles,
        'collisions': collisions,
        'collisionShapes': collisionShapes.map((c) => c.toJson()).toList(),
        'layers': layers.map((l) => l.toJson()).toList(),
        'sceneType': sceneType.name,
        'mechanics': mechanics.toJson(),
        'camera': camera.toJson(),
        'localVariables': localVariables.map((v) => v.toJson()).toList(),
        'actors': actors.map((a) => a.toJson()).toList(),
        'triggers': triggers.map((t) => t.toJson()).toList(),
        'onInitEvents': onInitEvents.map((e) => e.toJson()).toList(),
        'onUpdateEvents': onUpdateEvents.map((e) => e.toJson()).toList(),
        'onButtonEvents': onButtonEvents.map((e) => e.toJson()).toList(),
      };

  factory GameScene.fromJson(Map<String, dynamic> json, {int indexFallback = 0}) {
    final w = (json['widthTiles'] as num?)?.toInt() ?? 20;
    final h = (json['heightTiles'] as num?)?.toInt() ?? 12;
    final st = SceneType.values.firstWhere(
      (e) => e.name == (json['sceneType'] as String? ?? 'topDown'),
      orElse: () => SceneType.topDown,
    );
    final rawTiles = (json['tiles'] as List<dynamic>? ?? [])
        .map((e) => (e as num).toInt())
        .toList();
    final rawCols = (json['collisions'] as List<dynamic>? ?? [])
        .map((e) => (e as num).toInt())
        .toList();
    final parsedShapes = (json['collisionShapes'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SceneCollisionZone.fromJson)
        .toList();
    final parsedLayers = (json['layers'] as List<dynamic>? ?? [])
        .map((l) => SceneLayer.fromJson(l as Map<String, dynamic>))
        .toList();

    return GameScene(
      id: json['id'] as String? ?? 'scene_0',
      name: json['name'] as String? ?? 'Scene',
      worldX: (json['worldX'] as num?)?.toDouble() ?? (60.0 + (indexFallback % 3) * 280.0),
      worldY: (json['worldY'] as num?)?.toDouble() ?? (60.0 + (indexFallback ~/ 3) * 220.0),
      widthTiles: w,
      heightTiles: h,
      tileSize: (json['tileSize'] as num?)?.toInt(),
      tilesetId: json['tilesetId'] as String? ?? 'ts_main',
      backgroundColorIndex: (json['backgroundColorIndex'] as num?)?.toInt() ?? 0,
      backgroundPngBase64: json['backgroundPngBase64'] as String?,
      tiles: rawTiles.length == w * h ? rawTiles : List<int>.filled(w * h, 0),
      collisions:
          rawCols.length == w * h ? rawCols : List<int>.filled(w * h, 0),
      collisionShapes: parsedShapes,
      layers: parsedLayers,
      sceneType: st,
      mechanics: json['mechanics'] != null
          ? SceneMechanics.fromJson(json['mechanics'] as Map<String, dynamic>)
          : SceneMechanics.forSceneType(st),
      camera: json['camera'] != null
          ? SceneCameraConfig.fromJson(json['camera'] as Map<String, dynamic>)
          : SceneCameraConfig(),
      localVariables: json['localVariables'] != null
          ? (json['localVariables'] as List<dynamic>)
              .map((v) => GameVariable.fromJson(v as Map<String, dynamic>))
              .toList()
          : GameVariable.defaultLocalSet(),
      actors: (json['actors'] as List<dynamic>? ?? [])
          .map((a) => GameActor.fromJson(a as Map<String, dynamic>))
          .toList(),
      triggers: (json['triggers'] as List<dynamic>? ?? [])
          .map((t) => GameTrigger.fromJson(t as Map<String, dynamic>))
          .toList(),
      onInitEvents: _parseEvents(json['onInitEvents']),
      onUpdateEvents: _parseEvents(json['onUpdateEvents']),
      onButtonEvents: _parseEvents(json['onButtonEvents']),
    );
  }

  GameScene clone() => GameScene(
        id: id,
        name: name,
        worldX: worldX,
        worldY: worldY,
        widthTiles: widthTiles,
        heightTiles: heightTiles,
        tileSize: tileSize,
        tilesetId: tilesetId,
        backgroundColorIndex: backgroundColorIndex,
        backgroundPngBase64: backgroundPngBase64,
        tiles: List<int>.from(tiles),
        collisions: List<int>.from(collisions),
        collisionShapes: collisionShapes.map((c) => c.clone()).toList(),
        layers: layers.map((l) => l.clone()).toList(),
        sceneType: sceneType,
        mechanics: mechanics.clone(),
        camera: camera.clone(),
        localVariables: localVariables.map((v) => v.clone()).toList(),
        actors: actors.map((a) => a.clone()).toList(),
        triggers: triggers.map((t) => t.clone()).toList(),
        onInitEvents: onInitEvents.map((e) => e.clone()).toList(),
        onUpdateEvents: onUpdateEvents.map((e) => e.clone()).toList(),
        onButtonEvents: onButtonEvents.map((e) => e.clone()).toList(),
      );
}

List<GameEvent> _parseEvents(dynamic raw) {
  if (raw is! List) return [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(GameEvent.fromJson)
      .toList();
}
