import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

/// Decodes and caches crisp ui.Image instances for spritesheets, tilesets, scene backgrounds, and parallax layers.
class PixelImageCache {
  final Map<String, ui.Image> _sprites = {};
  final Map<String, ui.Image> _tilesets = {};
  final Map<String, ui.Image> _backgrounds = {};
  final Map<String, ui.Image> _layerImages = {};

  ui.Image? spriteImage(String spriteId) => _sprites[spriteId];
  ui.Image? tilesetImage(String tilesetId) => _tilesets[tilesetId];
  ui.Image? backgroundImage(String sceneId) => _backgrounds[sceneId];
  ui.Image? layerImage(String sceneId, String layerId) =>
      _layerImages['$sceneId:$layerId'];

  Future<void> rebuildForProject(GameProject project) async {
    clear();
    for (final sprite in project.sprites) {
      final img = await buildSpriteSheetImage(sprite, project.palette);
      if (img != null) _sprites[sprite.id] = img;
    }
    for (final tileset in project.tilesets) {
      final img = await buildTilesetImage(tileset, project.palette);
      if (img != null) _tilesets[tileset.id] = img;
    }
    for (final scene in project.scenes) {
      if (scene.backgroundPngBase64 != null &&
          scene.backgroundPngBase64!.isNotEmpty) {
        final img = await decodeBase64Image(scene.backgroundPngBase64!);
        if (img != null) _backgrounds[scene.id] = img;
      }
      for (final layer in scene.layers) {
        if (layer.pngBase64 != null && layer.pngBase64!.isNotEmpty) {
          final img = await decodeBase64Image(layer.pngBase64!);
          if (img != null) _layerImages['${scene.id}:${layer.id}'] = img;
        }
      }
    }
  }

  Future<void> refreshSprite(SpriteAsset sprite, List<int> palette) async {
    _sprites[sprite.id]?.dispose();
    final img = await buildSpriteSheetImage(sprite, palette);
    if (img != null) {
      _sprites[sprite.id] = img;
    } else {
      _sprites.remove(sprite.id);
    }
  }

  Future<void> refreshTileset(TilesetAsset tileset, List<int> palette) async {
    _tilesets[tileset.id]?.dispose();
    final img = await buildTilesetImage(tileset, palette);
    if (img != null) {
      _tilesets[tileset.id] = img;
    } else {
      _tilesets.remove(tileset.id);
    }
  }

  Future<void> refreshBackground(String sceneId, String? base64Png) async {
    _backgrounds[sceneId]?.dispose();
    if (base64Png == null || base64Png.isEmpty) {
      _backgrounds.remove(sceneId);
      return;
    }
    final img = await decodeBase64Image(base64Png);
    if (img != null) {
      _backgrounds[sceneId] = img;
    }
  }

  Future<void> refreshLayerImage(
    String sceneId,
    String layerId,
    String? base64Png,
  ) async {
    final key = '$sceneId:$layerId';
    _layerImages[key]?.dispose();
    if (base64Png == null || base64Png.isEmpty) {
      _layerImages.remove(key);
      return;
    }
    final img = await decodeBase64Image(base64Png);
    if (img != null) {
      _layerImages[key] = img;
    }
  }

  void clear() {
    for (final img in _sprites.values) {
      img.dispose();
    }
    for (final img in _tilesets.values) {
      img.dispose();
    }
    for (final img in _backgrounds.values) {
      img.dispose();
    }
    for (final img in _layerImages.values) {
      img.dispose();
    }
    _sprites.clear();
    _tilesets.clear();
    _backgrounds.clear();
    _layerImages.clear();
  }

  static Future<ui.Image?> decodeBase64Image(String base64Str) async {
    try {
      final bytes = base64Decode(base64Str);
      return await decodeBytesImage(bytes);
    } catch (_) {
      return null;
    }
  }

  static Future<ui.Image?> decodeBytesImage(Uint8List bytes) async {
    try {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(bytes, (ui.Image img) {
        if (!completer.isCompleted) completer.complete(img);
      });
      return await completer.future;
    } catch (_) {
      return null;
    }
  }

  static Future<ui.Image?> buildSpriteSheetImage(
    SpriteAsset sprite,
    List<int> palette,
  ) async {
    if (sprite.isExternalPng) {
      return await decodeBase64Image(sprite.pngBase64!);
    }
    if (sprite.pixelFrames.isEmpty) return null;
    final fw = sprite.frameWidth;
    final fh = sprite.frameHeight;
    final count = sprite.pixelFrames.length;
    final totalW = fw * count;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..isAntiAlias = false;

    for (int f = 0; f < count; f++) {
      final frame = sprite.pixelFrames[f];
      final offsetX = f * fw;
      for (int y = 0; y < fh; y++) {
        for (int x = 0; x < fw; x++) {
          final srcIdx = y * fw + x;
          final colorIdx = srcIdx < frame.length ? frame[srcIdx] : -1;
          if (colorIdx < 0) continue;
          paint.color = ui.Color(palette[colorIdx % palette.length]);
          canvas.drawRect(
            ui.Rect.fromLTWH((offsetX + x).toDouble(), y.toDouble(), 1, 1),
            paint,
          );
        }
      }
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(totalW, fh);
    picture.dispose();
    return image;
  }

  static Future<ui.Image?> buildTilesetImage(
    TilesetAsset tileset,
    List<int> palette,
  ) async {
    if (tileset.isExternalPng) {
      return await decodeBase64Image(tileset.pngBase64!);
    }
    if (tileset.pixelTiles.isEmpty) return null;
    final ts = tileset.tileSize;
    final count = tileset.pixelTiles.length;
    final totalW = ts * count;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..isAntiAlias = false;

    for (int t = 0; t < count; t++) {
      final tile = tileset.pixelTiles[t];
      final offsetX = t * ts;
      for (int y = 0; y < ts; y++) {
        for (int x = 0; x < ts; x++) {
          final srcIdx = y * ts + x;
          final colorIdx = srcIdx < tile.length ? tile[srcIdx] : -1;
          if (colorIdx < 0) continue;
          paint.color = ui.Color(palette[colorIdx % palette.length]);
          canvas.drawRect(
            ui.Rect.fromLTWH((offsetX + x).toDouble(), y.toDouble(), 1, 1),
            paint,
          );
        }
      }
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(totalW, ts);
    picture.dispose();
    return image;
  }
}
