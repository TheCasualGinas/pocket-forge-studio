import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:pocket_forge/engine/retro_audio_service.dart';
import 'package:pocket_forge/models/game_event.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/game_scene.dart';

class ActiveDialogue {
  final String speaker;
  final String fullText;
  final String portraitSpriteId;
  double elapsed = 0;
  static const double charsPerSecond = 38.0;

  ActiveDialogue({
    required this.speaker,
    required this.fullText,
    this.portraitSpriteId = '',
  });

  int get visibleCount =>
      (elapsed * charsPerSecond).floor().clamp(0, fullText.length);

  bool get isComplete => visibleCount >= fullText.length;

  String get visibleText => fullText.substring(0, visibleCount);

  void revealAll() {
    elapsed = fullText.length / charsPerSecond + 1.0;
  }
}

class ActiveChoices {
  final String prompt;
  final List<EventChoice> choices;
  int selectedIndex = 0;

  ActiveChoices({
    required this.prompt,
    required this.choices,
  });
}

class RuntimeActor {
  final GameActor def;
  double x; // pixel coordinates
  double y;
  final double originX;
  final double originY;
  String facing;
  bool visible;
  int hp;
  double animTime = 0;
  String? animOverride;
  double patrolDir = 1.0;
  double wanderTimer = 0;
  double wanderVx = 0;
  double wanderVy = 0;
  double touchCooldown = 0;
  double hitFlashTimer = 0;
  double updateTimer = 0;

  // Scripted move interpolation
  bool isScriptMoving = false;
  double moveTargetX = 0;
  double moveTargetY = 0;
  double moveSpeed = 48;

  RuntimeActor({
    required this.def,
    required int tileSize,
  })  : x = def.x * tileSize.toDouble(),
        y = def.y * tileSize.toDouble(),
        originX = def.x * tileSize.toDouble(),
        originY = def.y * tileSize.toDouble(),
        facing = def.facing,
        visible = def.visible,
        hp = def.maxHp;

  String currentAnimKey(bool moving) {
    if (animOverride != null && animOverride!.isNotEmpty) return animOverride!;
    return moving ? 'walk_$facing' : 'idle_$facing';
  }
}

class RuntimeProjectile {
  double x;
  double y;
  double vx;
  double vy;
  final bool fromPlayer;
  final int damage;
  final String spriteId;
  double life;

  RuntimeProjectile({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.fromPlayer,
    required this.damage,
    required this.spriteId,
    this.life = 2.0,
  });
}

class _ScriptFrame {
  final List<GameEvent> events;
  final String? ownerActorId;
  final String? ownerTriggerId;
  int index = 0;

  _ScriptFrame(this.events, {this.ownerActorId, this.ownerTriggerId});
}

/// Complete headless-testable 2D retro game engine supporting Top-Down, Platformer,
/// Adventure/Action, Point & Click, Camera Zoom/Pan/Shake, AI, HUD, Global & Local Variables, and nested GB Studio events.
class GameRuntime extends ChangeNotifier {
  final GameProject project;
  final RetroAudioService? audio;

  late GameScene currentScene;
  final Map<String, int> variables = {}; // Global variables (persisted across scenes)
  final Map<String, int> sceneLocalVars = {}; // Reset on scene leave (GB Studio style)
  final Map<String, Map<String, int>> actorLocalVars = {};
  final Map<String, Map<String, int>> triggerLocalVars = {};
  final List<RuntimeActor> actors = [];
  final List<RuntimeProjectile> projectiles = [];

  // Player state
  double playerX = 0;
  double playerY = 0;
  double playerVx = 0;
  double playerVy = 0;
  String playerFacing = 'down';
  bool playerOnGround = false;
  bool playerOnLadder = false;
  int playerHp = 5;
  int playerMaxHp = 5;
  double playerInvulnTimer = 0;
  double playerAttackTimer = 0;
  double playerAnimTime = 0;
  String? playerAnimOverride;
  bool gameOver = false;

  // Input flags
  bool inputLeft = false;
  bool inputRight = false;
  bool inputUp = false;
  bool inputDown = false;

  // HUD runtime state
  bool hudShowHp = true;
  bool hudShowScore = true;
  String hudScoreVar = 'coins';

  // Camera runtime state (world pixel center & zoom)
  CameraMode camMode = CameraMode.followPlayer;
  double camX = 0;
  double camY = 0;
  double camFixedX = 0;
  double camFixedY = 0;
  String? camTargetActorId;
  double camZoom = 1.0;
  double camTargetZoom = 1.0;
  bool camClamp = true;
  double shakeTimer = 0;
  double shakeIntensity = 0;
  double shakeOffsetX = 0;
  double shakeOffsetY = 0;
  double fadeAlpha = 0.0;
  double _fadeTarget = 0.0;
  double _fadeSpeed = 0.0;

  // Event execution state
  final List<_ScriptFrame> _scriptStack = [];
  ActiveDialogue? activeDialogue;
  ActiveChoices? activeChoices;
  double _waitTimer = 0;
  RuntimeActor? _waitingMoveActor;
  bool _waitingPlayerMove = false;
  double _playerMoveTargetX = 0;
  double _playerMoveTargetY = 0;
  double _playerMoveSpeed = 64;
  String? _lastTriggerId;
  double _sceneUpdateTimer = 0;

  final Random _rng = Random(7);

  GameRuntime({
    required this.project,
    this.audio,
    String? initialSceneId,
  }) {
    reset(initialSceneId: initialSceneId);
  }

  int get tileSize => currentScene.tileSize ?? project.tileSize;
  bool get isScriptBusy =>
      _scriptStack.isNotEmpty ||
      activeDialogue != null ||
      activeChoices != null ||
      _waitTimer > 0 ||
      _waitingMoveActor != null ||
      _waitingPlayerMove;

  int get scoreValue => variables[hudScoreVar] ?? 0;

  void reset({String? initialSceneId}) {
    variables.clear();
    for (final v in project.variables) {
      variables[v.name] = v.initialValue;
    }
    playerMaxHp = project.playerMaxHp;
    playerHp = project.playerMaxHp;
    playerInvulnTimer = 0;
    playerAttackTimer = 0;
    playerAnimOverride = null;
    gameOver = false;
    hudShowHp = project.hud.showHp;
    hudShowScore = project.hud.showScore;
    hudScoreVar = project.hud.scoreVariable;
    fadeAlpha = 0.0;
    _fadeTarget = 0.0;

    final startId = initialSceneId ?? project.startSceneId;
    loadScene(
      startId,
      spawnX: project.playerStartX,
      spawnY: project.playerStartY,
      facing: 'down',
    );
  }

  void loadScene(
    String sceneId, {
    required int spawnX,
    required int spawnY,
    String facing = 'down',
  }) {
    final target = project.findScene(sceneId);
    if (target == null) return;
    currentScene = target;
    _scriptStack.clear();
    activeDialogue = null;
    activeChoices = null;
    _waitTimer = 0;
    _waitingMoveActor = null;
    _waitingPlayerMove = false;
    projectiles.clear();
    _lastTriggerId = null;

    playerX = spawnX * tileSize.toDouble();
    playerY = spawnY * tileSize.toDouble();
    playerVx = 0;
    playerVy = 0;
    playerFacing = facing;
    playerOnGround = false;
    playerOnLadder = false;
    playerAnimOverride = null;

    actors.clear();
    // Reset all GB Studio Local Variables whenever entering/leaving a Scene
    sceneLocalVars.clear();
    for (final v in currentScene.localVariables) {
      sceneLocalVars[v.name] = v.initialValue;
    }
    actorLocalVars.clear();
    triggerLocalVars.clear();
    for (final t in currentScene.triggers) {
      final map = <String, int>{};
      for (final v in t.localVariables) {
        map[v.name] = v.initialValue;
      }
      triggerLocalVars[t.id] = map;
    }
    for (final def in currentScene.actors) {
      actors.add(RuntimeActor(def: def, tileSize: tileSize));
      final map = <String, int>{};
      for (final v in def.localVariables) {
        map[v.name] = v.initialValue;
      }
      actorLocalVars[def.id] = map;
    }

    // Initialize camera from scene config
    camMode = currentScene.camera.mode;
    camFixedX = currentScene.camera.fixedX * tileSize;
    camFixedY = currentScene.camera.fixedY * tileSize;
    camTargetActorId = currentScene.camera.targetActorId;
    camZoom = currentScene.camera.zoom.clamp(0.5, 3.0);
    camTargetZoom = camZoom;
    camClamp = currentScene.camera.clampToBounds;
    _snapCamera();

    // Queue actor onInit & scene onInit events
    for (final a in actors) {
      if (a.def.onInitEvents.isNotEmpty) {
        _pushScript(a.def.onInitEvents, ownerActorId: a.def.id);
      }
    }
    if (currentScene.onInitEvents.isNotEmpty) {
      _pushScript(currentScene.onInitEvents);
    }
    _advanceScripts();
    notifyListeners();
  }

  void _pushScript(
    List<GameEvent> events, {
    String? ownerActorId,
    String? ownerTriggerId,
  }) {
    if (events.isEmpty) return;
    _scriptStack.add(_ScriptFrame(
      events,
      ownerActorId: ownerActorId,
      ownerTriggerId: ownerTriggerId,
    ));
  }

  Map<String, int> _localVarMap(String? ownerActorId, String? ownerTriggerId) {
    if (ownerActorId != null) {
      return actorLocalVars.putIfAbsent(ownerActorId, () => {});
    }
    if (ownerTriggerId != null) {
      return triggerLocalVars.putIfAbsent(ownerTriggerId, () => {});
    }
    return sceneLocalVars;
  }

  /// Called when player taps A button (interact / jump / advance dialogue / confirm choice).
  void pressA() {
    if (gameOver) {
      reset();
      return;
    }
    if (activeDialogue != null) {
      if (!activeDialogue!.isComplete) {
        activeDialogue!.revealAll();
      } else {
        activeDialogue = null;
        _advanceScripts();
      }
      notifyListeners();
      return;
    }
    if (activeChoices != null) {
      chooseOption(activeChoices!.selectedIndex);
      return;
    }
    if (isScriptBusy) return;

    // Platformer Jump
    if (currentScene.mechanics.movementMode == MovementMode.sideScroll &&
        (playerOnGround || playerOnLadder)) {
      playerVy = -currentScene.mechanics.jumpForce;
      playerOnGround = false;
      playerOnLadder = false;
      audio?.playSfx(project.findAudio('sfx_jump'));
      notifyListeners();
      return;
    }

    // Otherwise check interacting with an actor in front of the player
    _tryInteractFacing();
  }

  /// Called when player taps B button (attack / shoot projectile / custom onButton).
  void pressB() {
    if (gameOver || activeDialogue != null || activeChoices != null || isScriptBusy) {
      return;
    }
    if (currentScene.mechanics.allowAttack) {
      playerAttackTimer = 0.22;
      _spawnProjectile(
        shooterX: playerX,
        shooterY: playerY,
        facing: playerFacing,
        fromPlayer: true,
        speed: currentScene.mechanics.projectileSpeed,
        damage: 1,
        spriteId: currentScene.mechanics.projectileSpriteId ?? 'spr_fireball',
      );
      audio?.playSfx(project.findAudio('sfx_shoot'));
    }
    if (currentScene.onButtonEvents.isNotEmpty) {
      _pushScript(currentScene.onButtonEvents);
      _advanceScripts();
    }
    notifyListeners();
  }

  /// Direct screen tap in world coordinates (essential for Point & Click / Visual Novel).
  void tapWorld(double worldX, double worldY) {
    if (gameOver) {
      reset();
      return;
    }
    if (activeDialogue != null) {
      pressA();
      return;
    }
    if (activeChoices != null || isScriptBusy) return;
    if (!currentScene.mechanics.allowTapInteract) return;

    // Find actor under tap (generous hit box for touch screens!)
    for (final a in actors.reversed) {
      if (!a.visible) continue;
      if (worldX >= a.x - 4 &&
          worldX <= a.x + tileSize + 4 &&
          worldY >= a.y - 4 &&
          worldY <= a.y + tileSize + 4) {
        if (a.def.onInteractEvents.isNotEmpty) {
          _pushScript(a.def.onInteractEvents, ownerActorId: a.def.id);
          _advanceScripts();
          notifyListeners();
          return;
        }
      }
    }

    // Also check Triggers on tap in Point & Click mode
    for (final trig in currentScene.triggers) {
      final tx = trig.x * tileSize.toDouble();
      final ty = trig.y * tileSize.toDouble();
      final tw = trig.width * tileSize.toDouble();
      final th = trig.height * tileSize.toDouble();
      if (worldX >= tx && worldX <= tx + tw && worldY >= ty && worldY <= ty + th) {
        if (trig.onEnterEvents.isNotEmpty) {
          _pushScript(trig.onEnterEvents, ownerTriggerId: trig.id);
          _advanceScripts();
          notifyListeners();
          return;
        }
      }
    }
  }

  void selectChoiceIndex(int idx) {
    if (activeChoices == null) return;
    activeChoices!.selectedIndex =
        idx.clamp(0, activeChoices!.choices.length - 1);
    audio?.playSfx(project.findAudio('sfx_select'));
    notifyListeners();
  }

  void chooseOption(int idx) {
    final c = activeChoices;
    if (c == null || c.choices.isEmpty) return;
    final chosen = c.choices[idx.clamp(0, c.choices.length - 1)];
    final ownerActorId = _scriptStack.isNotEmpty ? _scriptStack.last.ownerActorId : null;
    final ownerTrigId = _scriptStack.isNotEmpty ? _scriptStack.last.ownerTriggerId : null;
    activeChoices = null;
    audio?.playSfx(project.findAudio('sfx_select'));
    if (chosen.events.isNotEmpty) {
      _pushScript(
        chosen.events,
        ownerActorId: ownerActorId,
        ownerTriggerId: ownerTrigId,
      );
    }
    _advanceScripts();
    notifyListeners();
  }

  void _tryInteractFacing() {
    double checkX = playerX + tileSize * 0.5;
    double checkY = playerY + tileSize * 0.5;
    final reach = tileSize * 0.95;
    switch (playerFacing) {
      case 'up':
        checkY -= reach;
        break;
      case 'down':
        checkY += reach;
        break;
      case 'left':
        checkX -= reach;
        break;
      case 'right':
        checkX += reach;
        break;
    }
    for (final a in actors) {
      if (!a.visible || a.def.onInteractEvents.isEmpty) continue;
      if (checkX >= a.x - 4 &&
          checkX <= a.x + tileSize + 4 &&
          checkY >= a.y - 4 &&
          checkY <= a.y + tileSize + 4) {
        _pushScript(a.def.onInteractEvents, ownerActorId: a.def.id);
        _advanceScripts();
        notifyListeners();
        return;
      }
    }
  }

  /// Main simulation tick (dt in seconds, typically ~0.016s).
  void update(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);

    // Fade transition
    if (_fadeSpeed > 0) {
      if (fadeAlpha < _fadeTarget) {
        fadeAlpha = (fadeAlpha + _fadeSpeed * dt).clamp(0.0, _fadeTarget);
      } else if (fadeAlpha > _fadeTarget) {
        fadeAlpha = (fadeAlpha - _fadeSpeed * dt).clamp(_fadeTarget, 1.0);
      } else {
        _fadeSpeed = 0;
      }
    }

    // Camera shake
    if (shakeTimer > 0) {
      shakeTimer = (shakeTimer - dt).clamp(0.0, 10.0);
      shakeOffsetX = (_rng.nextDouble() * 2 - 1) * shakeIntensity;
      shakeOffsetY = (_rng.nextDouble() * 2 - 1) * shakeIntensity;
    } else {
      shakeOffsetX = 0;
      shakeOffsetY = 0;
    }

    // Smooth camera zoom
    if ((camZoom - camTargetZoom).abs() > 0.005) {
      camZoom += (camTargetZoom - camZoom) * (dt * 6.0).clamp(0.0, 1.0);
    } else {
      camZoom = camTargetZoom;
    }

    // Dialogue typewriter progression
    if (activeDialogue != null) {
      activeDialogue!.elapsed += dt;
      _updateCamera(dt);
      notifyListeners();
      return;
    }

    // Waiting for Choice selection
    if (activeChoices != null) {
      _updateCamera(dt);
      notifyListeners();
      return;
    }

    // Script wait timer
    if (_waitTimer > 0) {
      _waitTimer = (_waitTimer - dt).clamp(0.0, 60.0);
      if (_waitTimer == 0) {
        _advanceScripts();
      }
    }

    // Scripted actor/player movement
    if (_waitingMoveActor != null) {
      final a = _waitingMoveActor!;
      final dx = a.moveTargetX - a.x;
      final dy = a.moveTargetY - a.y;
      final dist = sqrt(dx * dx + dy * dy);
      final step = a.moveSpeed * dt;
      if (dist <= step || dist < 0.5) {
        a.x = a.moveTargetX;
        a.y = a.moveTargetY;
        a.isScriptMoving = false;
        _waitingMoveActor = null;
        _advanceScripts();
      } else {
        a.x += (dx / dist) * step;
        a.y += (dy / dist) * step;
        a.animTime += dt;
      }
    } else if (_waitingPlayerMove) {
      final dx = _playerMoveTargetX - playerX;
      final dy = _playerMoveTargetY - playerY;
      final dist = sqrt(dx * dx + dy * dy);
      final step = _playerMoveSpeed * dt;
      if (dist <= step || dist < 0.5) {
        playerX = _playerMoveTargetX;
        playerY = _playerMoveTargetY;
        _waitingPlayerMove = false;
        _advanceScripts();
      } else {
        playerX += (dx / dist) * step;
        playerY += (dy / dist) * step;
        playerAnimTime += dt;
      }
    }

    if (!gameOver && !isScriptBusy) {
      _updatePlayer(dt);
      _updateActors(dt);
      _updateProjectiles(dt);
      _checkTriggers();
      if (currentScene.onUpdateEvents.isNotEmpty) {
        _sceneUpdateTimer += dt;
        if (_sceneUpdateTimer >= 0.5) {
          _sceneUpdateTimer = 0;
          _pushScript(currentScene.onUpdateEvents);
          _advanceScripts();
        }
      }
    } else {
      // Still animate idle sprites while dialogue/scripts run
      for (final a in actors) {
        a.animTime += dt;
      }
    }

    _updateCamera(dt);
    notifyListeners();
  }

  void _updatePlayer(double dt) {
    if (playerInvulnTimer > 0) {
      playerInvulnTimer = (playerInvulnTimer - dt).clamp(0.0, 10.0);
    }
    if (playerAttackTimer > 0) {
      playerAttackTimer = (playerAttackTimer - dt).clamp(0.0, 5.0);
    }

    final mech = currentScene.mechanics;
    if (mech.movementMode == MovementMode.none) {
      playerAnimTime += dt;
      return;
    }

    double moveX = 0;
    double moveY = 0;
    if (inputLeft) moveX -= 1;
    if (inputRight) moveX += 1;
    if (inputUp) moveY -= 1;
    if (inputDown) moveY += 1;

    if (mech.movementMode == MovementMode.fourDir) {
      if (moveX != 0 && moveY != 0) {
        moveX *= 0.7071;
        moveY *= 0.7071;
      }
      if (moveX.abs() > moveY.abs()) {
        playerFacing = moveX > 0 ? 'right' : 'left';
      } else if (moveY != 0) {
        playerFacing = moveY > 0 ? 'down' : 'up';
      }
      playerVx = moveX * mech.moveSpeed;
      playerVy = moveY * mech.moveSpeed;
      _movePlayerWithCollision(playerVx * dt, playerVy * dt, isPlatformer: false);
    } else if (mech.movementMode == MovementMode.sideScroll) {
      if (moveX != 0) {
        playerFacing = moveX > 0 ? 'right' : 'left';
      }
      playerVx = moveX * mech.moveSpeed;

      // Check ladder overlap at center of player
      final centerTileX = ((playerX + tileSize * 0.5) / tileSize).floor();
      final centerTileY = ((playerY + tileSize * 0.5) / tileSize).floor();
      final onLadderTile =
          currentScene.collisionAt(centerTileX, centerTileY) == CollisionType.ladder;

      if (onLadderTile && (inputUp || inputDown)) {
        playerOnLadder = true;
      } else if (!onLadderTile) {
        playerOnLadder = false;
      }

      if (playerOnLadder) {
        playerVy = moveY * mech.moveSpeed * 0.85;
      } else {
        playerVy = (playerVy + mech.gravity * dt).clamp(-320.0, 320.0);
      }

      _movePlayerWithCollision(playerVx * dt, playerVy * dt, isPlatformer: true);
    }

    // Hazard tile check
    final cx = ((playerX + tileSize * 0.5) / tileSize).floor();
    final cy = ((playerY + tileSize * 0.7) / tileSize).floor();
    if (currentScene.collisionAt(cx, cy) == CollisionType.hazard) {
      _damagePlayer(1);
    }

    playerAnimTime += dt;
  }

  void _movePlayerWithCollision(
    double dx,
    double dy, {
    required bool isPlatformer,
  }) {
    final pc = project.playerCollider;
    final boxW = pc.width.clamp(4.0, tileSize * 2.0);
    final boxH = pc.height.clamp(4.0, tileSize * 2.0);
    final offX = (tileSize - boxW) * 0.5 + pc.offsetX;
    final offY = (tileSize - boxH) * 0.5 + pc.offsetY;
    final colEnabled = pc.enabled;

    // Horizontal step (with smooth slope climb support in Platformer mode)
    final nextX = playerX + dx;
    if (!colEnabled || !_collidesSolid(nextX + offX, playerY + offY, boxW, boxH)) {
      playerX = nextX;
    } else if (isPlatformer && dx != 0) {
      // Try stepping up along a slope up to 6px smoothly
      bool climbed = false;
      for (double step = 1.0; step <= 6.0; step += 1.0) {
        if (!_collidesSolid(nextX + offX, playerY - step + offY, boxW, boxH)) {
          playerX = nextX;
          playerY -= step;
          playerOnGround = true;
          climbed = true;
          break;
        }
      }
      if (!climbed) playerVx = 0;
    } else {
      playerVx = 0;
    }

    // Vertical step
    final nextY = playerY + dy;
    playerOnGround = false;
    final hitsSolid =
        colEnabled && _collidesSolid(playerX + offX, nextY + offY, boxW, boxH);
    bool hitsOneWay = false;
    if (colEnabled && isPlatformer && dy >= 0 && !inputDown) {
      final oldBottom = playerY + offY + boxH;
      final newBottom = nextY + offY + boxH;
      final leftTile = ((playerX + offX) / tileSize).floor();
      final rightTile = ((playerX + offX + boxW - 0.1) / tileSize).floor();
      final footTile = (newBottom / tileSize).floor();
      final platformTop = footTile * tileSize.toDouble();
      if (oldBottom <= platformTop + 2.5 && newBottom >= platformTop) {
        for (int tx = leftTile; tx <= rightTile; tx++) {
          if (currentScene.collisionAt(tx, footTile) == CollisionType.oneWay) {
            hitsOneWay = true;
            playerY = platformTop - (offY + boxH);
            playerVy = 0;
            playerOnGround = true;
            break;
          }
        }
      }
    }

    if (!hitsOneWay) {
      if (!hitsSolid) {
        playerY = nextY;
      } else {
        if (dy > 0) playerOnGround = true;
        playerVy = 0;
      }
    }

    // Clamp to scene bounds
    final maxX = (currentScene.widthTiles - 1) * tileSize.toDouble();
    final maxY = (currentScene.heightTiles - 1) * tileSize.toDouble();
    playerX = playerX.clamp(0.0, maxX);
    playerY = playerY.clamp(0.0, maxY);
  }

  bool _collidesSolid(double x, double y, double w, double h) {
    final left = (x / tileSize).floor();
    final right = ((x + w - 0.1) / tileSize).floor();
    final top = (y / tileSize).floor();
    final bottom = ((y + h - 0.1) / tileSize).floor();

    for (int ty = top; ty <= bottom; ty++) {
      for (int tx = left; tx <= right; tx++) {
        if (currentScene.collisionAt(tx, ty) == CollisionType.solid) {
          return true;
        }
      }
    }

    // Check Godot-style custom SceneCollisionZones (rect, circle, slopeLeft, slopeRight, triangleUp)
    for (final z in currentScene.collisionShapes) {
      if (_rectHitsShape(x, y, w, h, z.shape, z.x, z.y, z.width, z.height)) {
        return true;
      }
    }

    // Check solid actors using each Actor's built-in EntityCollider
    for (final a in actors) {
      if (!a.visible) continue;
      final c = a.def.collider;
      if (!c.enabled || !a.def.solid) continue;
      final ax = c.leftAt(a.x, tileSize);
      final ay = c.topAt(a.y, tileSize);
      if (_rectHitsShape(x, y, w, h, c.shape, ax, ay, c.width, c.height)) {
        return true;
      }
    }
    return false;
  }

  bool _rectHitsShape(
    double rx,
    double ry,
    double rw,
    double rh,
    CollisionShapeKind shape,
    double sx,
    double sy,
    double sw,
    double sh,
  ) {
    if (!_rectsOverlap(rx, ry, rw, rh, sx, sy, sw, sh)) return false;
    switch (shape) {
      case CollisionShapeKind.rect:
        return true;
      case CollisionShapeKind.circle:
        final cx = sx + sw * 0.5;
        final cy = sy + sh * 0.5;
        final radius = min(sw, sh) * 0.5;
        final closestX = cx.clamp(rx, rx + rw);
        final closestY = cy.clamp(ry, ry + rh);
        final ddx = cx - closestX;
        final ddy = cy - closestY;
        return (ddx * ddx + ddy * ddy) < (radius * radius);
      case CollisionShapeKind.slopeLeft:
        // Solid triangle on bottom-right: (sx, sy+sh) -> (sx+sw, sy) -> (sx+sw, sy+sh)
        final t = ((rx + rw - sx) / sw).clamp(0.0, 1.0);
        final surfaceY = sy + sh * (1.0 - t);
        return (ry + rh) > surfaceY + 0.5;
      case CollisionShapeKind.slopeRight:
        // Solid triangle on bottom-left: (sx, sy) -> (sx+sw, sy+sh) -> (sx, sy+sh)
        final t = ((rx - sx) / sw).clamp(0.0, 1.0);
        final surfaceY = sy + sh * t;
        return (ry + rh) > surfaceY + 0.5;
      case CollisionShapeKind.triangleUp:
        // Apex at top-center (sx + sw/2, sy), base at bottom (sx..sx+sw, sy+sh)
        final midX = sx + sw * 0.5;
        final probeX = (rx + rw * 0.5).clamp(sx, sx + sw);
        final distFromMid = (probeX - midX).abs() / (sw * 0.5);
        final surfaceY = sy + sh * distFromMid;
        return (ry + rh) > surfaceY + 0.5;
    }
  }

  void _updateActors(double dt) {
    for (final a in actors) {
      if (!a.visible) continue;
      a.animTime += dt;
      if (a.touchCooldown > 0) {
        a.touchCooldown = (a.touchCooldown - dt).clamp(0.0, 5.0);
      }
      if (a.hitFlashTimer > 0) {
        a.hitFlashTimer = (a.hitFlashTimer - dt).clamp(0.0, 2.0);
      }

      // Built-in AI behaviors
      final rangePx = a.def.behaviorRange * tileSize.toDouble();
      final speed = a.def.behaviorSpeed;
      switch (a.def.behavior) {
        case ActorBehavior.none:
          break;
        case ActorBehavior.patrolHorizontal:
          final nextX = a.x + a.patrolDir * speed * dt;
          if ((nextX - a.originX).abs() > rangePx ||
              _tileSolidAt(nextX + (a.patrolDir > 0 ? tileSize - 2 : 2), a.y + tileSize * 0.5)) {
            a.patrolDir = -a.patrolDir;
          } else {
            a.x = nextX;
          }
          a.facing = a.patrolDir >= 0 ? 'right' : 'left';
          break;
        case ActorBehavior.patrolVertical:
          final nextY = a.y + a.patrolDir * speed * dt;
          if ((nextY - a.originY).abs() > rangePx ||
              _tileSolidAt(a.x + tileSize * 0.5, nextY + (a.patrolDir > 0 ? tileSize - 2 : 2))) {
            a.patrolDir = -a.patrolDir;
          } else {
            a.y = nextY;
          }
          a.facing = a.patrolDir >= 0 ? 'down' : 'up';
          break;
        case ActorBehavior.wander:
          a.wanderTimer -= dt;
          if (a.wanderTimer <= 0) {
            a.wanderTimer = 1.0 + _rng.nextDouble() * 1.5;
            final pick = _rng.nextInt(5);
            a.wanderVx = pick == 1 ? speed : (pick == 2 ? -speed : 0);
            a.wanderVy = pick == 3 ? speed : (pick == 4 ? -speed : 0);
          }
          final nx = a.x + a.wanderVx * dt;
          final ny = a.y + a.wanderVy * dt;
          if ((nx - a.originX).abs() <= rangePx &&
              !_tileSolidAt(nx + tileSize * 0.5, a.y + tileSize * 0.5)) {
            a.x = nx;
          }
          if ((ny - a.originY).abs() <= rangePx &&
              !_tileSolidAt(a.x + tileSize * 0.5, ny + tileSize * 0.5)) {
            a.y = ny;
          }
          if (a.wanderVx.abs() > a.wanderVy.abs()) {
            a.facing = a.wanderVx > 0 ? 'right' : 'left';
          } else if (a.wanderVy != 0) {
            a.facing = a.wanderVy > 0 ? 'down' : 'up';
          }
          break;
        case ActorBehavior.chasePlayer:
          final dx = playerX - a.x;
          final dy = playerY - a.y;
          final dist = sqrt(dx * dx + dy * dy);
          if (dist > 4 && dist <= rangePx) {
            final nx = a.x + (dx / dist) * speed * dt;
            final ny = a.y + (dy / dist) * speed * dt;
            if (!_tileSolidAt(nx + tileSize * 0.5, a.y + tileSize * 0.5)) {
              a.x = nx;
            }
            if (!_tileSolidAt(a.x + tileSize * 0.5, ny + tileSize * 0.5)) {
              a.y = ny;
            }
            a.facing = dx.abs() > dy.abs()
                ? (dx > 0 ? 'right' : 'left')
                : (dy > 0 ? 'down' : 'up');
          }
          break;
      }

      // Check touch overlap with player
      if (_rectsOverlap(
        playerX + 2,
        playerY + 2,
        tileSize - 4,
        tileSize - 4,
        a.x + 2,
        a.y + 2,
        tileSize - 4,
        tileSize - 4,
      )) {
        if (a.def.contactDamage > 0) {
          _damagePlayer(a.def.contactDamage);
        }
        if (a.def.onTouchEvents.isNotEmpty && a.touchCooldown <= 0) {
          a.touchCooldown = 0.7;
          _pushScript(a.def.onTouchEvents, ownerActorId: a.def.id);
          _advanceScripts();
          return;
        }
      }

      // Periodic onUpdate events on actors
      if (a.def.onUpdateEvents.isNotEmpty) {
        a.updateTimer += dt;
        if (a.updateTimer >= 1.0) {
          a.updateTimer = 0;
          _pushScript(a.def.onUpdateEvents, ownerActorId: a.def.id);
          _advanceScripts();
          return;
        }
      }
    }
  }

  void _updateProjectiles(double dt) {
    for (int i = projectiles.length - 1; i >= 0; i--) {
      final p = projectiles[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
      if (p.life <= 0 || _tileSolidAt(p.x + tileSize * 0.5, p.y + tileSize * 0.5)) {
        projectiles.removeAt(i);
        continue;
      }

      if (p.fromPlayer) {
        bool hit = false;
        for (final a in actors) {
          if (!a.visible || !a.def.isEnemy) continue;
          if (_rectsOverlap(
            p.x + 3,
            p.y + 3,
            tileSize - 6,
            tileSize - 6,
            a.x + 2,
            a.y + 2,
            tileSize - 4,
            tileSize - 4,
          )) {
            a.hp -= p.damage;
            a.hitFlashTimer = 0.2;
            hit = true;
            if (a.hp <= 0) {
              a.visible = false;
              if (a.def.onDefeatEvents.isNotEmpty) {
                _pushScript(a.def.onDefeatEvents, ownerActorId: a.def.id);
                _advanceScripts();
              }
            } else if (a.def.onHitEvents.isNotEmpty) {
              _pushScript(a.def.onHitEvents, ownerActorId: a.def.id);
              _advanceScripts();
            }
            break;
          }
        }
        if (hit) projectiles.removeAt(i);
      } else {
        if (_rectsOverlap(
          p.x + 3,
          p.y + 3,
          tileSize - 6,
          tileSize - 6,
          playerX + 2,
          playerY + 2,
          tileSize - 4,
          tileSize - 4,
        )) {
          _damagePlayer(p.damage);
          projectiles.removeAt(i);
        }
      }
    }
  }

  void _checkTriggers() {
    final px = playerX + tileSize * 0.5;
    final py = playerY + tileSize * 0.5;
    String? insideId;
    for (final t in currentScene.triggers) {
      final tx = t.x * tileSize.toDouble();
      final ty = t.y * tileSize.toDouble();
      final tw = t.width * tileSize.toDouble();
      final th = t.height * tileSize.toDouble();
      if (px >= tx && px <= tx + tw && py >= ty && py <= ty + th) {
        insideId = t.id;
        if (_lastTriggerId != t.id && t.onEnterEvents.isNotEmpty) {
          _lastTriggerId = t.id;
          _pushScript(t.onEnterEvents, ownerTriggerId: t.id);
          _advanceScripts();
          return;
        }
      }
    }
    if (insideId == null) {
      _lastTriggerId = null;
    }
  }

  void _damagePlayer(int amount) {
    if (playerInvulnTimer > 0 || gameOver) return;
    playerHp = (playerHp - amount).clamp(0, playerMaxHp);
    playerInvulnTimer = 0.9;
    shakeIntensity = 3.5;
    shakeTimer = 0.2;
    audio?.playSfx(project.findAudio('sfx_hit'));
    if (playerHp <= 0) {
      gameOver = true;
    }
  }

  void _spawnProjectile({
    required double shooterX,
    required double shooterY,
    required String facing,
    required bool fromPlayer,
    required double speed,
    required int damage,
    required String spriteId,
  }) {
    double vx = 0;
    double vy = 0;
    switch (facing) {
      case 'up':
        vy = -speed;
        break;
      case 'down':
        vy = speed;
        break;
      case 'left':
        vx = -speed;
        break;
      case 'right':
        vx = speed;
        break;
      case 'toPlayer':
        final dx = playerX - shooterX;
        final dy = playerY - shooterY;
        final dist = sqrt(dx * dx + dy * dy).clamp(1.0, 9999.0);
        vx = (dx / dist) * speed;
        vy = (dy / dist) * speed;
        break;
      default:
        vx = speed;
    }
    projectiles.add(RuntimeProjectile(
      x: shooterX,
      y: shooterY,
      vx: vx,
      vy: vy,
      fromPlayer: fromPlayer,
      damage: damage,
      spriteId: spriteId,
    ));
  }

  void _advanceScripts() {
    int safety = 0;
    while (_scriptStack.isNotEmpty &&
        activeDialogue == null &&
        activeChoices == null &&
        _waitTimer <= 0 &&
        _waitingMoveActor == null &&
        !_waitingPlayerMove &&
        safety < 200) {
      safety++;
      final frame = _scriptStack.last;
      if (frame.index >= frame.events.length) {
        _scriptStack.removeLast();
        continue;
      }
      final ev = frame.events[frame.index];
      frame.index++;
      final sceneChanged =
          _executeEvent(ev, frame.ownerActorId, frame.ownerTriggerId);
      if (sceneChanged) return;
    }
  }

  bool _executeEvent(
    GameEvent ev,
    String? ownerActorId,
    String? ownerTriggerId,
  ) {
    final p = ev.params;
    switch (ev.type) {
      case GameEventType.showDialogue:
        activeDialogue = ActiveDialogue(
          speaker: (p['speaker'] ?? '').toString(),
          fullText: _interpolateVars(
            (p['text'] ?? '').toString(),
            ownerActorId: ownerActorId,
            ownerTriggerId: ownerTriggerId,
          ),
          portraitSpriteId: (p['portraitSpriteId'] ?? '').toString(),
        );
        return false;

      case GameEventType.showChoices:
        if (ev.choices.isNotEmpty) {
          activeChoices = ActiveChoices(
            prompt: _interpolateVars(
              (p['prompt'] ?? '').toString(),
              ownerActorId: ownerActorId,
              ownerTriggerId: ownerTriggerId,
            ),
            choices: ev.choices,
          );
        }
        return false;

      case GameEventType.screenFade:
        final dir = (p['direction'] ?? 'out').toString();
        final ms = ((p['durationMs'] as num?)?.toDouble() ?? 400.0).clamp(50.0, 5000.0);
        _fadeTarget = dir == 'out' ? 1.0 : 0.0;
        _fadeSpeed = 1000.0 / ms;
        return false;

      case GameEventType.setVariable:
        final isLocal = (p['varScope'] ?? 'global') == 'local';
        final store = isLocal ? _localVarMap(ownerActorId, ownerTriggerId) : variables;
        final name = (p['varName'] ?? 'var').toString();
        final op = (p['op'] ?? 'set').toString();
        final val = (p['value'] as num?)?.toInt() ?? 0;
        final cur = store[name] ?? 0;
        if (op == 'add') {
          store[name] = cur + val;
        } else if (op == 'sub') {
          store[name] = cur - val;
        } else {
          store[name] = val;
        }
        return false;

      case GameEventType.ifCondition:
        final isLocal = (p['varScope'] ?? 'global') == 'local';
        final store = isLocal ? _localVarMap(ownerActorId, ownerTriggerId) : variables;
        final name = (p['varName'] ?? '').toString();
        final op = (p['op'] ?? '==').toString();
        final val = (p['value'] as num?)?.toInt() ?? 0;
        final cur = store[name] ?? 0;
        final matched = switch (op) {
          '==' => cur == val,
          '!=' => cur != val,
          '>' => cur > val,
          '<' => cur < val,
          '>=' => cur >= val,
          '<=' => cur <= val,
          _ => cur == val,
        };
        final branch = matched ? ev.thenEvents : ev.elseEvents;
        if (branch.isNotEmpty) {
          _pushScript(
            branch,
            ownerActorId: ownerActorId,
            ownerTriggerId: ownerTriggerId,
          );
        }
        return false;

      case GameEventType.wait:
        final ms = ((p['durationMs'] as num?)?.toDouble() ?? 500.0).clamp(0.0, 15000.0);
        _waitTimer = ms / 1000.0;
        return false;

      case GameEventType.moveActor:
        final target = (p['target'] ?? 'self').toString();
        final dx = ((p['dx'] as num?)?.toDouble() ?? 0.0) * tileSize;
        final dy = ((p['dy'] as num?)?.toDouble() ?? 0.0) * tileSize;
        final spd = ((p['speed'] as num?)?.toDouble() ?? 48.0).clamp(8.0, 300.0);
        if (target == 'player') {
          _playerMoveTargetX = playerX + dx;
          _playerMoveTargetY = playerY + dy;
          _playerMoveSpeed = spd;
          _waitingPlayerMove = true;
        } else {
          final a = _resolveActor(target, ownerActorId);
          if (a != null) {
            a.moveTargetX = a.x + dx;
            a.moveTargetY = a.y + dy;
            a.moveSpeed = spd;
            a.isScriptMoving = true;
            _waitingMoveActor = a;
          }
        }
        return false;

      case GameEventType.setActorVisible:
        final a = _resolveActor((p['target'] ?? 'self').toString(), ownerActorId);
        if (a != null) {
          a.visible = p['visible'] == true;
        }
        return false;

      case GameEventType.setActorAnimation:
        final target = (p['target'] ?? 'self').toString();
        final anim = (p['animation'] ?? '').toString();
        if (target == 'player') {
          playerAnimOverride = anim.isEmpty ? null : anim;
        } else {
          final a = _resolveActor(target, ownerActorId);
          if (a != null) a.animOverride = anim.isEmpty ? null : anim;
        }
        return false;

      case GameEventType.setActorPosition:
        final target = (p['target'] ?? 'player').toString();
        final tx = ((p['x'] as num?)?.toDouble() ?? 0) * tileSize;
        final ty = ((p['y'] as num?)?.toDouble() ?? 0) * tileSize;
        if (target == 'player') {
          playerX = tx;
          playerY = ty;
        } else {
          final a = _resolveActor(target, ownerActorId);
          if (a != null) {
            a.x = tx;
            a.y = ty;
          }
        }
        return false;

      case GameEventType.cameraControl:
        final modeStr = (p['mode'] ?? 'followPlayer').toString();
        camMode = CameraMode.values.firstWhere(
          (m) => m.name == modeStr,
          orElse: () => CameraMode.followPlayer,
        );
        camFixedX = ((p['x'] as num?)?.toDouble() ?? 8) * tileSize;
        camFixedY = ((p['y'] as num?)?.toDouble() ?? 5) * tileSize;
        camTargetActorId = (p['actorId'] ?? '').toString();
        camTargetZoom = ((p['zoom'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0);
        if (p['smooth'] == false) {
          camZoom = camTargetZoom;
          _snapCamera();
        }
        return false;

      case GameEventType.cameraShake:
        shakeIntensity = ((p['intensity'] as num?)?.toDouble() ?? 4.0).clamp(1.0, 16.0);
        shakeTimer = ((p['durationMs'] as num?)?.toDouble() ?? 250.0) / 1000.0;
        return false;

      case GameEventType.shootProjectile:
        final shooterKey = (p['shooter'] ?? 'player').toString();
        final dir = (p['direction'] ?? 'facing').toString();
        final speed = ((p['speed'] as num?)?.toDouble() ?? 130.0).clamp(20.0, 400.0);
        final dmg = (p['damage'] as num?)?.toInt() ?? 1;
        final sprId = (p['spriteId'] ?? '').toString().isNotEmpty
            ? p['spriteId'].toString()
            : (currentScene.mechanics.projectileSpriteId ?? 'spr_fireball');
        if (shooterKey == 'player') {
          _spawnProjectile(
            shooterX: playerX,
            shooterY: playerY,
            facing: dir == 'facing' ? playerFacing : dir,
            fromPlayer: true,
            speed: speed,
            damage: dmg,
            spriteId: sprId,
          );
        } else {
          final a = _resolveActor(shooterKey, ownerActorId);
          if (a != null) {
            _spawnProjectile(
              shooterX: a.x,
              shooterY: a.y,
              facing: dir == 'facing' ? a.facing : dir,
              fromPlayer: false,
              speed: speed,
              damage: dmg,
              spriteId: sprId,
            );
          }
        }
        return false;

      case GameEventType.modifyHp:
        final target = (p['target'] ?? 'player').toString();
        final delta = (p['delta'] as num?)?.toInt() ?? -1;
        if (target == 'player') {
          if (delta < 0) {
            _damagePlayer(-delta);
          } else {
            playerHp = (playerHp + delta).clamp(0, playerMaxHp);
          }
        } else {
          final a = _resolveActor(target, ownerActorId);
          if (a != null) {
            a.hp = (a.hp + delta).clamp(0, a.def.maxHp);
            if (a.hp <= 0) a.visible = false;
          }
        }
        return false;

      case GameEventType.setHud:
        hudShowHp = p['showHp'] == true;
        hudShowScore = p['showScore'] == true;
        if ((p['scoreVar'] ?? '').toString().isNotEmpty) {
          hudScoreVar = p['scoreVar'].toString();
        }
        return false;

      case GameEventType.changeScene:
        final nextId = (p['sceneId'] ?? '').toString();
        final sx = (p['spawnX'] as num?)?.toInt() ?? 2;
        final sy = (p['spawnY'] as num?)?.toInt() ?? 2;
        final facing = (p['facing'] ?? 'down').toString();
        if (nextId.isNotEmpty) {
          loadScene(nextId, spawnX: sx, spawnY: sy, facing: facing);
          return true;
        }
        return false;

      case GameEventType.playSound:
        final aid = (p['audioId'] ?? '').toString();
        audio?.playSfx(project.findAudio(aid));
        return false;

      case GameEventType.playMusic:
        final aid = (p['audioId'] ?? '').toString();
        final stop = p['stop'] == true;
        audio?.playMusic(project.findAudio(aid), stop: stop);
        return false;
    }
  }

  RuntimeActor? _resolveActor(String target, String? ownerActorId) {
    final lookupId = target == 'self' ? ownerActorId : target;
    if (lookupId == null || lookupId.isEmpty) return null;
    for (final a in actors) {
      if (a.def.id == lookupId) return a;
    }
    return null;
  }

  String _interpolateVars(
    String text, {
    String? ownerActorId,
    String? ownerTriggerId,
  }) {
    final localMap = _localVarMap(ownerActorId, ownerTriggerId);
    return text.replaceAllMapped(RegExp(r'\{(L:)?(\w+)\}'), (m) {
      final isExplicitLocal = m.group(1) != null;
      final key = m.group(2)!;
      if (isExplicitLocal) {
        return (localMap[key] ?? 0).toString();
      }
      return (localMap[key] ?? variables[key] ?? 0).toString();
    });
  }

  String currentPlayerAnimKey() {
    if (playerAnimOverride != null && playerAnimOverride!.isNotEmpty) {
      return playerAnimOverride!;
    }
    if (playerAttackTimer > 0) return 'attack';
    if (currentScene.mechanics.movementMode == MovementMode.sideScroll &&
        !playerOnGround &&
        !playerOnLadder) {
      return playerVy < 0 ? 'jump' : 'fall';
    }
    final moving = playerVx.abs() > 1 || playerVy.abs() > 1 || _waitingPlayerMove;
    return moving ? 'walk_$playerFacing' : 'idle_$playerFacing';
  }

  void _snapCamera() {
    final target = _desiredCameraCenter();
    camX = target.$1;
    camY = target.$2;
  }

  void _updateCamera(double dt) {
    final target = _desiredCameraCenter();
    final lerp = (dt * 8.0).clamp(0.0, 1.0);
    camX += (target.$1 - camX) * lerp;
    camY += (target.$2 - camY) * lerp;
  }

  (double, double) _desiredCameraCenter() {
    double tx = playerX + tileSize * 0.5;
    double ty = playerY + tileSize * 0.5;

    if (camMode == CameraMode.fixedPoint) {
      tx = camFixedX;
      ty = camFixedY;
    } else if (camMode == CameraMode.followActor && camTargetActorId != null) {
      final target = _resolveActor(camTargetActorId!, null);
      if (target != null) {
        tx = target.x + tileSize * 0.5;
        ty = target.y + tileSize * 0.5;
      }
    }

    if (camClamp) {
      final viewW = project.resolutionWidth / camZoom;
      final viewH = project.resolutionHeight / camZoom;
      final mapW = currentScene.widthTiles * tileSize.toDouble();
      final mapH = currentScene.heightTiles * tileSize.toDouble();
      if (mapW <= viewW) {
        tx = mapW * 0.5;
      } else {
        tx = tx.clamp(viewW * 0.5, mapW - viewW * 0.5);
      }
      if (mapH <= viewH) {
        ty = mapH * 0.5;
      } else {
        ty = ty.clamp(viewH * 0.5, mapH - viewH * 0.5);
      }
    }
    return (tx, ty);
  }

  bool _tileSolidAt(double px, double py) {
    final tx = (px / tileSize).floor();
    final ty = (py / tileSize).floor();
    return currentScene.collisionAt(tx, ty) == CollisionType.solid;
  }

  bool _rectsOverlap(
    double ax,
    double ay,
    double aw,
    double ah,
    double bx,
    double by,
    double bw,
    double bh,
  ) {
    return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
  }
}
