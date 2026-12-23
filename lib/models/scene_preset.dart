/// Size preset for creating new Scenes in either Tiles or Pixels mode.
class SceneSizePreset {
  final String id;
  final String name;
  final bool usePixels;
  final int width; // in tiles if !usePixels, or in pixels if usePixels
  final int height;
  final int tileSize; // pixels per tile (e.g. 8, 16, 24, 32)
  final bool isBuiltin;

  const SceneSizePreset({
    required this.id,
    required this.name,
    required this.usePixels,
    required this.width,
    required this.height,
    this.tileSize = 16,
    this.isBuiltin = false,
  });

  int get widthTiles => usePixels ? (width / tileSize).ceil().clamp(4, 120) : width.clamp(4, 120);
  int get heightTiles => usePixels ? (height / tileSize).ceil().clamp(4, 120) : height.clamp(4, 120);
  int get widthPixels => usePixels ? width : width * tileSize;
  int get heightPixels => usePixels ? height : height * tileSize;

  String get subtitle => usePixels
      ? '${width}×${height}px (${tileSize}px tile)'
      : '${width}×${height} tiles (${tileSize}px = ${widthPixels}×${heightPixels}px)';

  static const List<SceneSizePreset> builtins = [
    SceneSizePreset(
      id: 'pre_retro_16_9',
      name: 'Retro 16:9',
      usePixels: true,
      width: 256,
      height: 144,
      tileSize: 16,
      isBuiltin: true,
    ),
    SceneSizePreset(
      id: 'pre_hd_pixel',
      name: 'HD Pixel',
      usePixels: true,
      width: 320,
      height: 180,
      tileSize: 16,
      isBuiltin: true,
    ),
    SceneSizePreset(
      id: 'pre_gameboy',
      name: 'Game Boy',
      usePixels: true,
      width: 160,
      height: 144,
      tileSize: 16,
      isBuiltin: true,
    ),
    SceneSizePreset(
      id: 'pre_pico8',
      name: 'PICO-8',
      usePixels: true,
      width: 128,
      height: 128,
      tileSize: 8,
      isBuiltin: true,
    ),
    SceneSizePreset(
      id: 'pre_platform_wide',
      name: 'Wide Platformer',
      usePixels: false,
      width: 32,
      height: 12,
      tileSize: 16,
      isBuiltin: true,
    ),
    SceneSizePreset(
      id: 'pre_rpg_town',
      name: 'RPG Town',
      usePixels: false,
      width: 24,
      height: 18,
      tileSize: 16,
      isBuiltin: true,
    ),
  ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'usePixels': usePixels,
        'width': width,
        'height': height,
        'tileSize': tileSize,
      };

  factory SceneSizePreset.fromJson(Map<String, dynamic> json) => SceneSizePreset(
        id: json['id'] as String? ?? 'pre_${DateTime.now().microsecondsSinceEpoch}',
        name: json['name'] as String? ?? 'Custom Preset',
        usePixels: json['usePixels'] as bool? ?? false,
        width: (json['width'] as num?)?.toInt() ?? 20,
        height: (json['height'] as num?)?.toInt() ?? 12,
        tileSize: ((json['tileSize'] as num?)?.toInt() ?? 16).clamp(4, 64),
        isBuiltin: false,
      );
}
