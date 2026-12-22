import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/game_runtime.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

/// Renders the virtual resolution (256x144 or 320x180) with nearest-neighbor pixel crispness.
class GameCanvasPainter extends CustomPainter {
  final GameRuntime runtime;
  final PixelImageCache cache;

  GameCanvasPainter({
    required this.runtime,
    required this.cache,
  }) : super(repaint: runtime);

  @override
  void paint(Canvas canvas, Size size) {
    final proj = runtime.project;
    final scene = runtime.currentScene;
    final ts = proj.tileSize.toDouble();
    final resW = proj.resolutionWidth.toDouble();
    final resH = proj.resolutionHeight.toDouble();

    final scaleX = size.width / resW;
    final scaleY = size.height / resH;
    final scale = scaleX < scaleY ? scaleX : scaleY;
    final offsetX = (size.width - resW * scale) * 0.5;
    final offsetY = (size.height - resH * scale) * 0.5;

    // Outer letterbox background
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0B0D14),
    );

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(offsetX, offsetY, resW * scale, resH * scale));
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale, scale);

    // Scene background color
    final bgColor = RetroPalette.colorAt(proj.palette, scene.backgroundColorIndex);
    canvas.drawRect(Rect.fromLTWH(0, 0, resW, resH), Paint()..color = bgColor);

    // Camera transform (center -> zoom -> world offset + shake)
    canvas.save();
    canvas.translate(resW * 0.5 + runtime.shakeOffsetX, resH * 0.5 + runtime.shakeOffsetY);
    canvas.scale(runtime.camZoom, runtime.camZoom);
    canvas.translate(-runtime.camX, -runtime.camY);

    final pixelPaint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;

    // Optional imported PNG background image covering the scene
    final bgImg = cache.backgroundImage(scene.id);
    if (bgImg != null) {
      final mapRect = Rect.fromLTWH(
        0,
        0,
        scene.widthTiles * ts,
        scene.heightTiles * ts,
      );
      canvas.drawImageRect(
        bgImg,
        Rect.fromLTWH(0, 0, bgImg.width.toDouble(), bgImg.height.toDouble()),
        mapRect,
        pixelPaint,
      );
    }

    // Tilemap rendering
    final tileset = proj.findTileset(scene.tilesetId);
    final tilesetImg = tileset != null ? cache.tilesetImage(tileset.id) : null;
    if (tileset != null && tilesetImg != null) {
      final cols = tileset.columns;
      final srcTs = tileset.tileSize.toDouble();
      for (int y = 0; y < scene.heightTiles; y++) {
        for (int x = 0; x < scene.widthTiles; x++) {
          final tileIdx = scene.tileAt(x, y);
          if (tileIdx < 0) continue;
          final sx = (tileIdx % cols) * srcTs;
          final sy = (tileIdx ~/ cols) * srcTs;
          canvas.drawImageRect(
            tilesetImg,
            Rect.fromLTWH(sx, sy, srcTs, srcTs),
            Rect.fromLTWH(x * ts, y * ts, ts, ts),
            pixelPaint,
          );
        }
      }
    }

    // Actors
    for (final a in runtime.actors) {
      if (!a.visible) continue;
      final spr = proj.findSprite(a.def.spriteId);
      final moving = a.def.behavior != ActorBehavior.none || a.isScriptMoving;
      _drawSprite(
        canvas: canvas,
        sprite: spr,
        animKey: a.currentAnimKey(moving),
        animTime: a.animTime,
        x: a.x,
        y: a.y,
        paint: a.hitFlashTimer > 0
            ? (Paint()
              ..filterQuality = FilterQuality.none
              ..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcATop))
            : pixelPaint,
      );
    }

    // Player (hide in Point & Click if movementMode == none, or keep subtle)
    if (scene.mechanics.movementMode != MovementMode.none) {
      final blinkHide =
          runtime.playerInvulnTimer > 0 && ((runtime.playerInvulnTimer * 16).floor() % 2 == 0);
      if (!blinkHide) {
        final heroSpr = proj.findSprite(proj.playerSpriteId);
        _drawSprite(
          canvas: canvas,
          sprite: heroSpr,
          animKey: runtime.currentPlayerAnimKey(),
          animTime: runtime.playerAnimTime,
          x: runtime.playerX,
          y: runtime.playerY,
          paint: pixelPaint,
        );
      }
    }

    // Projectiles
    for (final p in runtime.projectiles) {
      final spr = proj.findSprite(p.spriteId);
      _drawSprite(
        canvas: canvas,
        sprite: spr,
        animKey: 'idle_down',
        animTime: 0,
        x: p.x,
        y: p.y,
        paint: pixelPaint,
      );
    }

    canvas.restore(); // End camera transform

    // Screen Fade overlay
    if (runtime.fadeAlpha > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, resW, resH),
        Paint()..color = Colors.black.withValues(alpha: runtime.fadeAlpha),
      );
    }

    // Retro HUD Overlay (in virtual coordinates)
    _drawHud(canvas, resW, resH);

    canvas.restore();
  }

  void _drawSprite({
    required Canvas canvas,
    required SpriteAsset? sprite,
    required String animKey,
    required double animTime,
    required double x,
    required double y,
    required Paint paint,
  }) {
    if (sprite == null) return;
    final img = cache.spriteImage(sprite.id);
    if (img == null) return;
    final anim = sprite.resolveAnimation(animKey);
    final frameCount = anim.frames.length;
    int frameIdx = 0;
    if (frameCount > 0) {
      final rawStep = (animTime * anim.fps).floor();
      final idxInList =
          anim.loop ? (rawStep % frameCount) : rawStep.clamp(0, frameCount - 1);
      frameIdx = anim.frames[idxInList].clamp(0, sprite.totalFrames - 1);
    }

    final cols = sprite.columns;
    final fw = sprite.frameWidth.toDouble();
    final fh = sprite.frameHeight.toDouble();
    final sx = (frameIdx % cols) * fw;
    final sy = (frameIdx ~/ cols) * fh;
    final src = Rect.fromLTWH(sx, sy, fw, fh);
    final dst = Rect.fromLTWH(x, y, fw, fh);

    if (anim.flipX) {
      canvas.save();
      canvas.translate(x + fw * 0.5, y + fh * 0.5);
      canvas.scale(-1, 1);
      canvas.drawImageRect(
        img,
        src,
        Rect.fromLTWH(-fw * 0.5, -fh * 0.5, fw, fh),
        paint,
      );
      canvas.restore();
    } else {
      canvas.drawImageRect(img, src, dst, paint);
    }
  }

  void _drawHud(Canvas canvas, double resW, double resH) {
    if (!runtime.hudShowHp && !runtime.hudShowScore) return;

    // Top translucent retro strip
    canvas.drawRect(
      Rect.fromLTWH(0, 0, resW, 14),
      Paint()..color = const Color(0xAA101322),
    );

    if (runtime.hudShowHp) {
      for (int i = 0; i < runtime.playerMaxHp; i++) {
        final filled = i < runtime.playerHp;
        canvas.drawRect(
          Rect.fromLTWH(4.0 + i * 9, 3, 7, 7),
          Paint()..color = filled ? const Color(0xFFFF0044) : const Color(0xFF3A4466),
        );
        if (filled) {
          canvas.drawRect(
            Rect.fromLTWH(5.0 + i * 9, 4, 2, 2),
            Paint()..color = const Color(0xFFF6757A),
          );
        }
      }
    }

    if (runtime.hudShowScore) {
      final tp = TextPainter(
        text: TextSpan(
          text: '${runtime.hudScoreVar.toUpperCase()}: ${runtime.scoreValue}',
          style: const TextStyle(
            color: Color(0xFFFEE761),
            fontSize: 8,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(resW - tp.width - 5, 2.5));
    }
  }

  /// Converts a screen-space tap Offset into world-space pixel coordinates.
  static Offset? screenToWorld(Offset localPos, Size canvasSize, GameRuntime runtime) {
    final resW = runtime.project.resolutionWidth.toDouble();
    final resH = runtime.project.resolutionHeight.toDouble();
    final scaleX = canvasSize.width / resW;
    final scaleY = canvasSize.height / resH;
    final scale = scaleX < scaleY ? scaleX : scaleY;
    final offsetX = (canvasSize.width - resW * scale) * 0.5;
    final offsetY = (canvasSize.height - resH * scale) * 0.5;

    final vx = (localPos.dx - offsetX) / scale;
    final vy = (localPos.dy - offsetY) / scale;
    if (vx < 0 || vy < 0 || vx > resW || vy > resH) return null;

    final worldX = (vx - resW * 0.5) / runtime.camZoom + runtime.camX;
    final worldY = (vy - resH * 0.5) / runtime.camZoom + runtime.camY;
    return Offset(worldX, worldY);
  }

  @override
  bool shouldRepaint(covariant GameCanvasPainter oldDelegate) => true;
}
