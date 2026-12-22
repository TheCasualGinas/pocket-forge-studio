import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:pocket_forge/engine/pixel_image_cache.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

/// Crisp nearest-neighbor thumbnail for a single frame of a SpriteAsset.
class SpriteFrameThumb extends StatelessWidget {
  final SpriteAsset sprite;
  final PixelImageCache cache;
  final int frameIndex;
  final double size;
  final bool flipX;

  const SpriteFrameThumb({
    super.key,
    required this.sprite,
    required this.cache,
    this.frameIndex = 0,
    this.size = 40,
    this.flipX = false,
  });

  @override
  Widget build(BuildContext context) {
    final img = cache.spriteImage(sprite.id);
    if (img == null) {
      return SizedBox(
        width: size,
        height: size,
        child: const Icon(Icons.image_not_supported, size: 18),
      );
    }
    return CustomPaint(
      size: Size(size, size),
      painter: _FramePainter(
        image: img,
        frameIndex: frameIndex.clamp(0, sprite.totalFrames - 1),
        columns: sprite.columns,
        frameW: sprite.frameWidth,
        frameH: sprite.frameHeight,
        flipX: flipX,
      ),
    );
  }
}

/// Crisp nearest-neighbor thumbnail for a single tile of a TilesetAsset.
class TileThumb extends StatelessWidget {
  final TilesetAsset tileset;
  final PixelImageCache cache;
  final int tileIndex;
  final double size;

  const TileThumb({
    super.key,
    required this.tileset,
    required this.cache,
    required this.tileIndex,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final img = cache.tilesetImage(tileset.id);
    if (img == null || tileIndex < 0) {
      return SizedBox(
        width: size,
        height: size,
        child: const ColoredBox(color: Color(0xFF181425)),
      );
    }
    return CustomPaint(
      size: Size(size, size),
      painter: _FramePainter(
        image: img,
        frameIndex: tileIndex.clamp(0, tileset.tileCount - 1),
        columns: tileset.columns,
        frameW: tileset.tileSize,
        frameH: tileset.tileSize,
        flipX: false,
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  final ui.Image image;
  final int frameIndex;
  final int columns;
  final int frameW;
  final int frameH;
  final bool flipX;

  _FramePainter({
    required this.image,
    required this.frameIndex,
    required this.columns,
    required this.frameW,
    required this.frameH,
    required this.flipX,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = (frameIndex % columns) * frameW.toDouble();
    final sy = (frameIndex ~/ columns) * frameH.toDouble();
    final src = Rect.fromLTWH(sx, sy, frameW.toDouble(), frameH.toDouble());

    final scaleX = size.width / frameW;
    final scaleY = size.height / frameH;
    final scale = scaleX < scaleY ? scaleX : scaleY;
    final dw = frameW * scale;
    final dh = frameH * scale;
    final dx = (size.width - dw) * 0.5;
    final dy = (size.height - dh) * 0.5;

    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;

    if (flipX) {
      canvas.save();
      canvas.translate(dx + dw * 0.5, dy + dh * 0.5);
      canvas.scale(-1, 1);
      canvas.drawImageRect(
        image,
        src,
        Rect.fromLTWH(-dw * 0.5, -dh * 0.5, dw, dh),
        paint,
      );
      canvas.restore();
    } else {
      canvas.drawImageRect(image, src, Rect.fromLTWH(dx, dy, dw, dh), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) =>
      old.image != image ||
      old.frameIndex != frameIndex ||
      old.flipX != flipX ||
      old.frameW != frameW ||
      old.frameH != frameH;
}
