enum SceneLayerType {
  parallaxBg,
  tile,
  entities,
  foreground,
  ui,
}

enum UiWidgetKind {
  hpBar,
  variableText,
  label,
  icon,
}

enum UiAnchor {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  custom,
}

/// Customizable UI/HUD widget rendered on a screen-fixed UI layer.
class UiHudWidget {
  String id;
  UiWidgetKind kind;
  String label;
  String varName;
  String varScope; // 'global' or 'local'
  UiAnchor anchor;
  double x;
  double y;
  int colorIndex;
  String spriteId;
  double fontSize;

  UiHudWidget({
    required this.id,
    required this.kind,
    this.label = '',
    this.varName = 'coins',
    this.varScope = 'global',
    this.anchor = UiAnchor.topLeft,
    this.x = 6,
    this.y = 4,
    this.colorIndex = 11,
    this.spriteId = '',
    this.fontSize = 8,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'label': label,
        'varName': varName,
        'varScope': varScope,
        'anchor': anchor.name,
        'x': x,
        'y': y,
        'colorIndex': colorIndex,
        'spriteId': spriteId,
        'fontSize': fontSize,
      };

  factory UiHudWidget.fromJson(Map<String, dynamic> json) => UiHudWidget(
        id: json['id'] as String? ?? 'ui_${DateTime.now().microsecondsSinceEpoch}',
        kind: UiWidgetKind.values.firstWhere(
          (k) => k.name == (json['kind'] as String? ?? 'label'),
          orElse: () => UiWidgetKind.label,
        ),
        label: json['label'] as String? ?? '',
        varName: json['varName'] as String? ?? 'coins',
        varScope: json['varScope'] as String? ?? 'global',
        anchor: UiAnchor.values.firstWhere(
          (a) => a.name == (json['anchor'] as String? ?? 'topLeft'),
          orElse: () => UiAnchor.topLeft,
        ),
        x: (json['x'] as num?)?.toDouble() ?? 6,
        y: (json['y'] as num?)?.toDouble() ?? 4,
        colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 11,
        spriteId: json['spriteId'] as String? ?? '',
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 8,
      );

  UiHudWidget clone() => UiHudWidget(
        id: id,
        kind: kind,
        label: label,
        varName: varName,
        varScope: varScope,
        anchor: anchor,
        x: x,
        y: y,
        colorIndex: colorIndex,
        spriteId: spriteId,
        fontSize: fontSize,
      );
}

/// Ordered Scene Layer supporting Parallax Backgrounds, multiple Tile layers,
/// Entities layer, Foreground overlays, and customizable screen-space UI/HUD layers.
class SceneLayer {
  String id;
  String name;
  SceneLayerType type;
  bool visible;
  double opacity;
  double parallaxX; // 0.0 = screen-fixed, 0.3 = distant parallax, 1.0 = world locked, >1.0 = foreground parallax
  double parallaxY;
  bool repeatX;
  bool repeatY;
  String? pngBase64;
  String? assetPath; // relative path e.g. assets/backgrounds/sky.png
  List<int> tiles;
  List<UiHudWidget> uiWidgets;

  SceneLayer({
    required this.id,
    required this.name,
    required this.type,
    this.visible = true,
    this.opacity = 1.0,
    this.parallaxX = 1.0,
    this.parallaxY = 1.0,
    this.repeatX = false,
    this.repeatY = false,
    this.pngBase64,
    this.assetPath,
    List<int>? tiles,
    List<UiHudWidget>? uiWidgets,
  })  : tiles = tiles ?? [],
        uiWidgets = uiWidgets ?? [];

  bool get isTileBased =>
      type == SceneLayerType.tile || type == SceneLayerType.foreground;

  int tileAt(int x, int y, int widthTiles, int heightTiles) {
    if (x < 0 || y < 0 || x >= widthTiles || y >= heightTiles) return -1;
    final idx = y * widthTiles + x;
    return idx < tiles.length ? tiles[idx] : -1;
  }

  void setTile(int x, int y, int widthTiles, int heightTiles, int tileIndex) {
    if (x < 0 || y < 0 || x >= widthTiles || y >= heightTiles) return;
    final needed = widthTiles * heightTiles;
    if (tiles.length < needed) {
      tiles = List<int>.from(tiles)..addAll(List<int>.filled(needed - tiles.length, -1));
    }
    tiles[y * widthTiles + x] = tileIndex;
  }

  void resizeTiles(int oldW, int oldH, int newW, int newH, {int fill = -1}) {
    if (!isTileBased) return;
    final next = List<int>.filled(newW * newH, fill);
    for (int y = 0; y < newH && y < oldH; y++) {
      for (int x = 0; x < newW && x < oldW; x++) {
        final srcIdx = y * oldW + x;
        if (srcIdx < tiles.length) {
          next[y * newW + x] = tiles[srcIdx];
        }
      }
    }
    tiles = next;
  }

  static List<SceneLayer> createDefaultStack({
    required int widthTiles,
    required int heightTiles,
    List<int>? groundTiles,
    String? backgroundPngBase64,
    bool includeDefaultHud = true,
    String scoreVar = 'coins',
  }) {
    final len = widthTiles * heightTiles;
    return [
      SceneLayer(
        id: 'layer_parallax_bg',
        name: 'Parallax BG',
        type: SceneLayerType.parallaxBg,
        parallaxX: 0.4,
        parallaxY: 0.4,
        repeatX: true,
        repeatY: false,
        pngBase64: backgroundPngBase64,
      ),
      SceneLayer(
        id: 'layer_ground',
        name: 'Ground Tiles',
        type: SceneLayerType.tile,
        parallaxX: 1.0,
        parallaxY: 1.0,
        tiles: groundTiles != null && groundTiles.length == len
            ? List<int>.from(groundTiles)
            : List<int>.filled(len, -1),
      ),
      SceneLayer(
        id: 'layer_decor',
        name: 'Decor Tiles',
        type: SceneLayerType.tile,
        parallaxX: 1.0,
        parallaxY: 1.0,
        tiles: List<int>.filled(len, -1),
      ),
      SceneLayer(
        id: 'layer_entities',
        name: 'Entities (Actors)',
        type: SceneLayerType.entities,
        parallaxX: 1.0,
        parallaxY: 1.0,
      ),
      SceneLayer(
        id: 'layer_foreground',
        name: 'Foreground',
        type: SceneLayerType.foreground,
        parallaxX: 1.0,
        parallaxY: 1.0,
        tiles: List<int>.filled(len, -1),
      ),
      SceneLayer(
        id: 'layer_ui',
        name: 'UI / HUD',
        type: SceneLayerType.ui,
        parallaxX: 0.0,
        parallaxY: 0.0,
        uiWidgets: includeDefaultHud
            ? [
                UiHudWidget(
                  id: 'hud_hp',
                  kind: UiWidgetKind.hpBar,
                  label: 'HP',
                  anchor: UiAnchor.topLeft,
                  x: 4,
                  y: 3,
                  colorIndex: 7,
                ),
                UiHudWidget(
                  id: 'hud_score',
                  kind: UiWidgetKind.variableText,
                  label: '★',
                  varName: scoreVar,
                  anchor: UiAnchor.topRight,
                  x: 5,
                  y: 3,
                  colorIndex: 11,
                  fontSize: 8,
                ),
              ]
            : [],
      ),
    ];
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'visible': visible,
        'opacity': opacity,
        'parallaxX': parallaxX,
        'parallaxY': parallaxY,
        'repeatX': repeatX,
        'repeatY': repeatY,
        'pngBase64': pngBase64,
        'assetPath': assetPath,
        'tiles': tiles,
        'uiWidgets': uiWidgets.map((w) => w.toJson()).toList(),
      };

  factory SceneLayer.fromJson(Map<String, dynamic> json) => SceneLayer(
        id: json['id'] as String? ?? 'layer_${DateTime.now().microsecondsSinceEpoch}',
        name: json['name'] as String? ?? 'Layer',
        type: SceneLayerType.values.firstWhere(
          (t) => t.name == (json['type'] as String? ?? 'tile'),
          orElse: () => SceneLayerType.tile,
        ),
        visible: json['visible'] as bool? ?? true,
        opacity: ((json['opacity'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 1.0),
        parallaxX: (json['parallaxX'] as num?)?.toDouble() ?? 1.0,
        parallaxY: (json['parallaxY'] as num?)?.toDouble() ?? 1.0,
        repeatX: json['repeatX'] as bool? ?? false,
        repeatY: json['repeatY'] as bool? ?? false,
        pngBase64: json['pngBase64'] as String?,
        assetPath: json['assetPath'] as String?,
        tiles: (json['tiles'] as List<dynamic>? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        uiWidgets: (json['uiWidgets'] as List<dynamic>? ?? [])
            .map((w) => UiHudWidget.fromJson(w as Map<String, dynamic>))
            .toList(),
      );

  SceneLayer clone() => SceneLayer(
        id: id,
        name: name,
        type: type,
        visible: visible,
        opacity: opacity,
        parallaxX: parallaxX,
        parallaxY: parallaxY,
        repeatX: repeatX,
        repeatY: repeatY,
        pngBase64: pngBase64,
        assetPath: assetPath,
        tiles: List<int>.from(tiles),
        uiWidgets: uiWidgets.map((w) => w.clone()).toList(),
      );
}
