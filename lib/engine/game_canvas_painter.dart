import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/game_runtime.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/game_layer.dart';
import 'package:pocket_forge/models/game_scene.dart';
import 'package:pocket_forge/models/palette.dart';
import 'package:pocket_forge/models/sprite_asset.dart';
import 'package:pocket_forge/services/font_service.dart';

/// Renders the virtual resolution (256x144 or 320x180) with nearest-neighbor pixel crispness,
/// full ordered Scene Layers (Parallax BG, Multi-Tile, Entities, Foreground, UI/HUD Widgets),
/// and project-selected Unicode / custom TTF fonts.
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

    // Scene base background color
    final bgColor = RetroPalette.colorAt(proj.palette, scene.backgroundColorIndex);
    canvas.drawRect(Rect.fromLTWH(0, 0, resW, resH), Paint()..color = bgColor);

    final pixelPaint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;

    final tileset = proj.findTileset(scene.tilesetId);
    final tilesetImg = tileset != null ? cache.tilesetImage(tileset.id) : null;

    // Render ordered layers (Parallax BG -> Tile layers -> Entities -> Foreground -> UI/HUD)
    bool drewEntities = false;
    bool drewUiLayer = false;

    for (final layer in scene.layers) {
      if (!layer.visible || layer.opacity <= 0.01) continue;
      final layerPaint = Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..color = Colors.white.withValues(alpha: layer.opacity);

      switch (layer.type) {
        case SceneLayerType.parallaxBg:
          final img = cache.layerImage(scene.id, layer.id) ??
              cache.backgroundImage(scene.id);
          if (img != null) {
            _drawParallaxLayer(
              canvas: canvas,
              img: img,
              layer: layer,
              resW: resW,
              resH: resH,
              mapW: scene.widthTiles * ts,
              mapH: scene.heightTiles * ts,
              paint: layerPaint,
            );
          }
          break;

        case SceneLayerType.tile:
        case SceneLayerType.foreground:
          if (tileset != null && tilesetImg != null) {
            canvas.save();
            _applyWorldCameraTransform(
              canvas,
              resW,
              resH,
              parallaxX: layer.parallaxX,
              parallaxY: layer.parallaxY,
            );
            _drawTileLayer(
              canvas: canvas,
              scene: scene,
              layer: layer,
              tileset: tileset,
              tilesetImg: tilesetImg,
              ts: ts,
              paint: layerPaint,
            );
            canvas.restore();
          }
          break;

        case SceneLayerType.entities:
          drewEntities = true;
          canvas.save();
          _applyWorldCameraTransform(canvas, resW, resH);
          _drawEntities(canvas, scene, pixelPaint);
          canvas.restore();
          break;

        case SceneLayerType.ui:
          drewUiLayer = true;
          _drawUiLayer(canvas, layer, resW, resH);
          break;
      }
    }

    if (!drewEntities) {
      canvas.save();
      _applyWorldCameraTransform(canvas, resW, resH);
      _drawEntities(canvas, scene, pixelPaint);
      canvas.restore();
    }

    // Screen Fade overlay
    if (runtime.fadeAlpha > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, resW, resH),
        Paint()..color = Colors.black.withValues(alpha: runtime.fadeAlpha),
      );
    }

    // Fallback default HUD if no UI layer exists on scene
    if (!drewUiLayer) {
      _drawFallbackHud(canvas, resW, resH);
    }

    canvas.restore();
  }

  void _applyWorldCameraTransform(
    Canvas canvas,
    double resW,
    double resH, {
    double parallaxX = 1.0,
    double parallaxY = 1.0,
  }) {
    canvas.translate(
      resW * 0.5 + runtime.shakeOffsetX,
      resH * 0.5 + runtime.shakeOffsetY,
    );
    canvas.scale(runtime.camZoom, runtime.camZoom);
    canvas.translate(-runtime.camX * parallaxX, -runtime.camY * parallaxY);
  }

  void _drawParallaxLayer({
    required Canvas canvas,
    required dynamic img,
    required SceneLayer layer,
    required double resW,
    required double resH,
    required double mapW,
    required double mapH,
    required Paint paint,
  }) {
    final iw = (img.width as int).toDouble();
    final ih = (img.height as int).toDouble();
    final src = Rect.fromLTWH(0, 0, iw, ih);

    if (layer.repeatX || layer.repeatY) {
      final drawH = layer.repeatY ? ih : resH;
      final drawW = layer.repeatY ? iw : (iw * (resH / ih)).clamp(16.0, 2048.0);
      final scrollX = -((runtime.camX * layer.parallaxX) % drawW);
      final scrollY = layer.repeatY
          ? -((runtime.camY * layer.parallaxY) % drawH)
          : 0.0;
      for (double x = scrollX - drawW; x < resW + drawW; x += drawW) {
        if (layer.repeatY) {
          for (double y = scrollY - drawH; y < resH + drawH; y += drawH) {
            canvas.drawImageRect(img, src, Rect.fromLTWH(x, y, drawW, drawH), paint);
          }
        } else {
          canvas.drawImageRect(img, src, Rect.fromLTWH(x, 0, drawW, drawH), paint);
        }
      }
    } else {
      canvas.save();
      _applyWorldCameraTransform(
        canvas,
        resW,
        resH,
        parallaxX: layer.parallaxX,
        parallaxY: layer.parallaxY,
      );
      canvas.drawImageRect(img, src, Rect.fromLTWH(0, 0, mapW, mapH), paint);
      canvas.restore();
    }
  }

  void _drawTileLayer({
    required Canvas canvas,
    required GameScene scene,
    required SceneLayer layer,
    required TilesetAsset tileset,
    required dynamic tilesetImg,
    required double ts,
    required Paint paint,
  }) {
    final cols = tileset.columns;
    final srcTs = tileset.tileSize.toDouble();
    for (int y = 0; y < scene.heightTiles; y++) {
      for (int x = 0; x < scene.widthTiles; x++) {
        final tileIdx = layer.tileAt(x, y, scene.widthTiles, scene.heightTiles);
        if (tileIdx < 0) continue;
        final sx = (tileIdx % cols) * srcTs;
        final sy = (tileIdx ~/ cols) * srcTs;
        canvas.drawImageRect(
          tilesetImg,
          Rect.fromLTWH(sx, sy, srcTs, srcTs),
          Rect.fromLTWH(x * ts, y * ts, ts, ts),
          paint,
        );
      }
    }
  }

  void _drawEntities(Canvas canvas, GameScene scene, Paint pixelPaint) {
    final proj = runtime.project;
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
              ..colorFilter =
                  const ColorFilter.mode(Colors.white, BlendMode.srcATop))
            : pixelPaint,
      );
    }

    if (scene.mechanics.movementMode != MovementMode.none) {
      final blinkHide = runtime.playerInvulnTimer > 0 &&
          ((runtime.playerInvulnTimer * 16).floor() % 2 == 0);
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

  void _drawUiLayer(Canvas canvas, SceneLayer layer, double resW, double resH) {
    final proj = runtime.project;
    final fontFamily = proj.resolveDefaultFont().familyName;

    // Subtle top bar if any top-anchored widgets exist
    final hasTop = layer.uiWidgets.any((w) =>
        w.anchor == UiAnchor.topLeft || w.anchor == UiAnchor.topRight);
    if (hasTop && (runtime.hudShowHp || runtime.hudShowScore)) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, resW, 14),
        Paint()..color = const Color(0xAA101322),
      );
    }

    for (final w in layer.uiWidgets) {
      if (w.kind == UiWidgetKind.hpBar) {
        if (!runtime.hudShowHp) continue;
        final totalW = runtime.playerMaxHp * 9.0;
        final pos = _anchorOrigin(w, resW, resH, totalW, 8);
        for (int i = 0; i < runtime.playerMaxHp; i++) {
          final filled = i < runtime.playerHp;
          canvas.drawRect(
            Rect.fromLTWH(pos.dx + i * 9, pos.dy, 7, 7),
            Paint()
              ..color = filled
                  ? RetroPalette.colorAt(proj.palette, w.colorIndex)
                  : const Color(0xFF3A4466),
          );
          if (filled) {
            canvas.drawRect(
              Rect.fromLTWH(pos.dx + i * 9 + 1, pos.dy + 1, 2, 2),
              Paint()..color = const Color(0xFFF6757A),
            );
          }
        }
      } else if (w.kind == UiWidgetKind.variableText) {
        if (!runtime.hudShowScore && w.varName == runtime.hudScoreVar) continue;
        final val = w.varScope == 'local'
            ? (runtime.sceneLocalVars[w.varName] ?? 0)
            : (runtime.variables[w.varName] ?? 0);
        final prefix = w.label.isNotEmpty ? '${w.label} ' : '${w.varName.toUpperCase()}: ';
        _paintUiText(
          canvas,
          '$prefix$val',
          w,
          resW,
          resH,
          fontFamily,
          RetroPalette.colorAt(proj.palette, w.colorIndex),
        );
      } else if (w.kind == UiWidgetKind.label) {
        _paintUiText(
          canvas,
          w.label,
          w,
          resW,
          resH,
          fontFamily,
          RetroPalette.colorAt(proj.palette, w.colorIndex),
        );
      } else if (w.kind == UiWidgetKind.icon) {
        final spr = proj.findSprite(w.spriteId);
        if (spr != null) {
          final pos = _anchorOrigin(w, resW, resH, spr.frameWidth.toDouble(),
              spr.frameHeight.toDouble());
          _drawSprite(
            canvas: canvas,
            sprite: spr,
            animKey: 'idle_down',
            animTime: runtime.playerAnimTime,
            x: pos.dx,
            y: pos.dy,
            paint: Paint()..filterQuality = FilterQuality.none,
          );
        }
      }
    }
  }

  void _paintUiText(
    Canvas canvas,
    String text,
    UiHudWidget w,
    double resW,
    double resH,
    String fontFamily,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: w.fontSize.clamp(6.0, 24.0),
          fontWeight: FontWeight.bold,
          fontFamily: fontFamily,
          fontFamilyFallback: FontService.universalFallbacks,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pos = _anchorOrigin(w, resW, resH, tp.width, tp.height);
    tp.paint(canvas, pos);
  }

  Offset _anchorOrigin(
    UiHudWidget w,
    double resW,
    double resH,
    double boxW,
    double boxH,
  ) {
    return switch (w.anchor) {
      UiAnchor.topLeft => Offset(w.x, w.y),
      UiAnchor.topRight => Offset(resW - boxW - w.x, w.y),
      UiAnchor.bottomLeft => Offset(w.x, resH - boxH - w.y),
      UiAnchor.bottomRight => Offset(resW - boxW - w.x, resH - boxH - w.y),
      UiAnchor.custom => Offset(w.x, w.y),
    };
  }

  void _drawFallbackHud(Canvas canvas, double resW, double resH) {
    if (!runtime.hudShowHp && !runtime.hudShowScore) return;
    final fontFamily = runtime.project.resolveDefaultFont().familyName;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, resW, 14),
      Paint()..color = const Color(0xAA101322),
    );
    if (runtime.hudShowHp) {
      for (int i = 0; i < runtime.playerMaxHp; i++) {
        final filled = i < runtime.playerHp;
        canvas.drawRect(
          Rect.fromLTWH(4.0 + i * 9, 3, 7, 7),
          Paint()
            ..color = filled ? const Color(0xFFFF0044) : const Color(0xFF3A4466),
        );
      }
    }
    if (runtime.hudShowScore) {
      final tp = TextPainter(
        text: TextSpan(
          text: '${runtime.hudScoreVar.toUpperCase()}: ${runtime.scoreValue}',
          style: TextStyle(
            color: const Color(0xFFFEE761),
            fontSize: 8,
            fontWeight: FontWeight.bold,
            fontFamily: fontFamily,
            fontFamilyFallback: FontService.universalFallbacks,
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
