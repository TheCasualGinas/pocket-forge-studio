/// Standard animation action keys that actors and the player can map frames to.
class StandardAnimationKeys {
  static const List<String> all = [
    'idle_down',
    'idle_up',
    'idle_left',
    'idle_right',
    'walk_down',
    'walk_up',
    'walk_left',
    'walk_right',
    'jump',
    'fall',
    'attack',
    'hurt',
  ];
}

/// Maps an action state (e.g., walk_right, jump, attack) to specific spritesheet frames.
class SpriteAnimation {
  List<int> frames;
  double fps;
  bool loop;
  bool flipX;

  SpriteAnimation({
    required this.frames,
    this.fps = 6.0,
    this.loop = true,
    this.flipX = false,
  });

  Map<String, dynamic> toJson() => {
        'frames': frames,
        'fps': fps,
        'loop': loop,
        'flipX': flipX,
      };

  factory SpriteAnimation.fromJson(Map<String, dynamic> json) => SpriteAnimation(
        frames: (json['frames'] as List<dynamic>? ?? [0])
            .map((e) => (e as num).toInt())
            .toList(),
        fps: (json['fps'] as num?)?.toDouble() ?? 6.0,
        loop: json['loop'] as bool? ?? true,
        flipX: json['flipX'] as bool? ?? false,
      );

  SpriteAnimation clone() => SpriteAnimation(
        frames: List<int>.from(frames),
        fps: fps,
        loop: loop,
        flipX: flipX,
      );
}

/// A pixel-art Sprite asset: supports BOTH external PNG spritesheets (linked to project assets/ folder)
/// AND built-in editable pixel frames.
class SpriteAsset {
  String id;
  String name;
  int frameWidth;
  int frameHeight;

  /// Base64-encoded PNG spritesheet (for inline/HTML export & fast load).
  String? pngBase64;
  /// Relative path inside project folder, e.g. 'assets/sprites/hero.png'.
  String? assetPath;
  int imageWidth;
  int imageHeight;

  /// Editable indexed pixel frames (each frame has frameWidth*frameHeight entries;
  /// -1 = transparent, 0..31 = index in project palette).
  List<List<int>> pixelFrames;

  /// Action -> SpriteAnimation mapping (e.g., 'walk_right' -> frames [1, 2]).
  Map<String, SpriteAnimation> animations;

  SpriteAsset({
    required this.id,
    required this.name,
    this.frameWidth = 16,
    this.frameHeight = 16,
    this.pngBase64,
    this.assetPath,
    this.imageWidth = 0,
    this.imageHeight = 0,
    List<List<int>>? pixelFrames,
    Map<String, SpriteAnimation>? animations,
  })  : pixelFrames = pixelFrames ?? [],
        animations = animations ??
            {
              'idle_down': SpriteAnimation(frames: [0], fps: 4),
            };

  bool get isExternalPng => pngBase64 != null && pngBase64!.isNotEmpty;

  int get columns {
    if (isExternalPng && imageWidth > 0 && frameWidth > 0) {
      return (imageWidth ~/ frameWidth).clamp(1, 256);
    }
    return pixelFrames.isEmpty ? 1 : pixelFrames.length;
  }

  int get rows {
    if (isExternalPng && imageHeight > 0 && frameHeight > 0) {
      return (imageHeight ~/ frameHeight).clamp(1, 256);
    }
    return 1;
  }

  int get totalFrames {
    if (isExternalPng) {
      return (columns * rows).clamp(1, 4096);
    }
    return pixelFrames.isEmpty ? 1 : pixelFrames.length;
  }

  SpriteAnimation resolveAnimation(String key) {
    if (animations.containsKey(key) && animations[key]!.frames.isNotEmpty) {
      return animations[key]!;
    }
    if (key.startsWith('walk_')) {
      final dir = key.substring(5);
      final idle = animations['idle_$dir'];
      if (idle != null && idle.frames.isNotEmpty) return idle;
    }
    if (key == 'fall' && animations['jump'] != null) {
      return animations['jump']!;
    }
    if (animations['idle_down'] != null &&
        animations['idle_down']!.frames.isNotEmpty) {
      return animations['idle_down']!;
    }
    if (animations.isNotEmpty) {
      return animations.values.first;
    }
    return SpriteAnimation(frames: [0]);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'frameWidth': frameWidth,
        'frameHeight': frameHeight,
        'pngBase64': pngBase64,
        'assetPath': assetPath,
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'pixelFrames': pixelFrames,
        'animations': animations.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory SpriteAsset.fromJson(Map<String, dynamic> json) => SpriteAsset(
        id: json['id'] as String? ?? 'spr_0',
        name: json['name'] as String? ?? 'Sprite',
        frameWidth: (json['frameWidth'] as num?)?.toInt() ?? 16,
        frameHeight: (json['frameHeight'] as num?)?.toInt() ?? 16,
        pngBase64: json['pngBase64'] as String?,
        assetPath: json['assetPath'] as String?,
        imageWidth: (json['imageWidth'] as num?)?.toInt() ?? 0,
        imageHeight: (json['imageHeight'] as num?)?.toInt() ?? 0,
        pixelFrames: (json['pixelFrames'] as List<dynamic>? ?? [])
            .map((frame) => (frame as List<dynamic>)
                .map((px) => (px as num).toInt())
                .toList())
            .toList(),
        animations: (json['animations'] as Map<String, dynamic>? ?? {}).map(
          (k, v) => MapEntry(
              k, SpriteAnimation.fromJson(v as Map<String, dynamic>)),
        ),
      );

  SpriteAsset clone() => SpriteAsset(
        id: id,
        name: name,
        frameWidth: frameWidth,
        frameHeight: frameHeight,
        pngBase64: pngBase64,
        assetPath: assetPath,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        pixelFrames: pixelFrames.map((f) => List<int>.from(f)).toList(),
        animations: animations.map((k, v) => MapEntry(k, v.clone())),
      );
}

/// Tileset asset supporting imported PNG tilesets (linked to project assets/ folder) or built-in pixel tiles.
class TilesetAsset {
  String id;
  String name;
  int tileSize;
  String? pngBase64;
  String? assetPath;
  int imageWidth;
  int imageHeight;
  List<List<int>> pixelTiles;
  List<String> tileNames;

  TilesetAsset({
    required this.id,
    required this.name,
    this.tileSize = 16,
    this.pngBase64,
    this.assetPath,
    this.imageWidth = 0,
    this.imageHeight = 0,
    List<List<int>>? pixelTiles,
    List<String>? tileNames,
  })  : pixelTiles = pixelTiles ?? [],
        tileNames = tileNames ?? [];

  bool get isExternalPng => pngBase64 != null && pngBase64!.isNotEmpty;

  int get columns {
    if (isExternalPng && imageWidth > 0 && tileSize > 0) {
      return (imageWidth ~/ tileSize).clamp(1, 256);
    }
    return pixelTiles.isEmpty ? 1 : pixelTiles.length;
  }

  int get rows {
    if (isExternalPng && imageHeight > 0 && tileSize > 0) {
      return (imageHeight ~/ tileSize).clamp(1, 256);
    }
    return 1;
  }

  int get tileCount {
    if (isExternalPng) return (columns * rows).clamp(1, 4096);
    return pixelTiles.length;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tileSize': tileSize,
        'pngBase64': pngBase64,
        'assetPath': assetPath,
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'pixelTiles': pixelTiles,
        'tileNames': tileNames,
      };

  factory TilesetAsset.fromJson(Map<String, dynamic> json) => TilesetAsset(
        id: json['id'] as String? ?? 'ts_0',
        name: json['name'] as String? ?? 'Tileset',
        tileSize: (json['tileSize'] as num?)?.toInt() ?? 16,
        pngBase64: json['pngBase64'] as String?,
        assetPath: json['assetPath'] as String?,
        imageWidth: (json['imageWidth'] as num?)?.toInt() ?? 0,
        imageHeight: (json['imageHeight'] as num?)?.toInt() ?? 0,
        pixelTiles: (json['pixelTiles'] as List<dynamic>? ?? [])
            .map((t) =>
                (t as List<dynamic>).map((px) => (px as num).toInt()).toList())
            .toList(),
        tileNames: (json['tileNames'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );

  TilesetAsset clone() => TilesetAsset(
        id: id,
        name: name,
        tileSize: tileSize,
        pngBase64: pngBase64,
        assetPath: assetPath,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        pixelTiles: pixelTiles.map((t) => List<int>.from(t)).toList(),
        tileNames: List<String>.from(tileNames),
      );
}

/// Audio asset supporting imported WAV/MP3/OGG files or built-in retro SFX synth presets.
class AudioAsset {
  String id;
  String name;
  String kind; // 'sfx' or 'bgm'
  String? builtinPreset;
  String? fileBase64;
  String? assetPath;
  String? mimeType;

  AudioAsset({
    required this.id,
    required this.name,
    this.kind = 'sfx',
    this.builtinPreset,
    this.fileBase64,
    this.assetPath,
    this.mimeType,
  });

  bool get isImported => fileBase64 != null && fileBase64!.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'builtinPreset': builtinPreset,
        'fileBase64': fileBase64,
        'assetPath': assetPath,
        'mimeType': mimeType,
      };

  factory AudioAsset.fromJson(Map<String, dynamic> json) => AudioAsset(
        id: json['id'] as String? ?? 'sfx_0',
        name: json['name'] as String? ?? 'Sound',
        kind: json['kind'] as String? ?? 'sfx',
        builtinPreset: json['builtinPreset'] as String?,
        fileBase64: json['fileBase64'] as String?,
        assetPath: json['assetPath'] as String?,
        mimeType: json['mimeType'] as String?,
      );

  AudioAsset clone() => AudioAsset(
        id: id,
        name: name,
        kind: kind,
        builtinPreset: builtinPreset,
        fileBase64: fileBase64,
        assetPath: assetPath,
        mimeType: mimeType,
      );
}

/// Font asset supporting bundled universal Unicode fonts AND custom imported TTF/OTF fonts.
class FontAsset {
  String id;
  String name;
  String familyName;
  bool isBuiltin;
  String? assetPath; // e.g. 'assets/fonts/my_pixel.ttf'
  String? fileBase64;
  String format; // 'ttf' or 'otf'

  FontAsset({
    required this.id,
    required this.name,
    required this.familyName,
    this.isBuiltin = false,
    this.assetPath,
    this.fileBase64,
    this.format = 'ttf',
  });

  static List<FontAsset> builtinDefaults() => [
        FontAsset(
          id: 'font_unifont',
          name: 'Unifont (Universal Unicode 65k+ ★♥)',
          familyName: 'PocketForgeUnifont',
          isBuiltin: true,
          format: 'otf',
        ),
        FontAsset(
          id: 'font_sans',
          name: 'DejaVu Sans (Multi-Language)',
          familyName: 'PocketForgeSans',
          isBuiltin: true,
          format: 'ttf',
        ),
        FontAsset(
          id: 'font_mono',
          name: 'DejaVu Sans Mono (Retro Mono)',
          familyName: 'PocketForgeMono',
          isBuiltin: true,
          format: 'ttf',
        ),
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'familyName': familyName,
        'isBuiltin': isBuiltin,
        'assetPath': assetPath,
        'fileBase64': fileBase64,
        'format': format,
      };

  factory FontAsset.fromJson(Map<String, dynamic> json) => FontAsset(
        id: json['id'] as String? ?? 'font_unifont',
        name: json['name'] as String? ?? 'Font',
        familyName: json['familyName'] as String? ?? 'PocketForgeUnifont',
        isBuiltin: json['isBuiltin'] as bool? ?? false,
        assetPath: json['assetPath'] as String?,
        fileBase64: json['fileBase64'] as String?,
        format: json['format'] as String? ?? 'ttf',
      );

  FontAsset clone() => FontAsset(
        id: id,
        name: name,
        familyName: familyName,
        isBuiltin: isBuiltin,
        assetPath: assetPath,
        fileBase64: fileBase64,
        format: format,
      );
}
