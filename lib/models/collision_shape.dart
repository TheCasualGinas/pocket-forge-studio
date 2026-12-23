/// Godot-inspired 2D collision shapes supported on both Scene maps and Entities (Player & Actors).
enum CollisionShapeKind {
  rect, // Box / Rectangle (custom W x H)
  circle, // Circle / Ellipse hitbox
  slopeLeft, // Ramp rising left-to-right (/)
  slopeRight, // Ramp rising right-to-left (\)
  triangleUp, // Upward-pointing triangle (△)
}

/// Built-in CollisionShape2D attached to every Actor and to the special Player Actor.
/// Coordinates are in game pixels relative to the sprite's top-left tile origin.
class EntityCollider {
  bool enabled;
  CollisionShapeKind shape;
  double width; // pixels (4..64)
  double height; // pixels (4..64)
  double offsetX; // pixels from sprite center (-32..32)
  double offsetY; // pixels from sprite center (-32..32)

  EntityCollider({
    this.enabled = true,
    this.shape = CollisionShapeKind.rect,
    this.width = 12.0,
    this.height = 12.0,
    this.offsetX = 0.0,
    this.offsetY = 0.0,
  });

  /// Returns the top-left X of this collider given the entity's top-left pixel position and tile size.
  double leftAt(double entityX, int tileSize) =>
      entityX + (tileSize - width) * 0.5 + offsetX;

  /// Returns the top-left Y of this collider given the entity's top-left pixel position and tile size.
  double topAt(double entityY, int tileSize) =>
      entityY + (tileSize - height) * 0.5 + offsetY;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'shape': shape.name,
        'width': width,
        'height': height,
        'offsetX': offsetX,
        'offsetY': offsetY,
      };

  factory EntityCollider.fromJson(Map<String, dynamic>? json) {
    if (json == null) return EntityCollider();
    return EntityCollider(
      enabled: json['enabled'] as bool? ?? true,
      shape: CollisionShapeKind.values.firstWhere(
        (e) => e.name == (json['shape'] as String? ?? 'rect'),
        orElse: () => CollisionShapeKind.rect,
      ),
      width: ((json['width'] as num?)?.toDouble() ?? 12.0).clamp(4.0, 64.0),
      height: ((json['height'] as num?)?.toDouble() ?? 12.0).clamp(4.0, 64.0),
      offsetX: ((json['offsetX'] as num?)?.toDouble() ?? 0.0).clamp(-32.0, 32.0),
      offsetY: ((json['offsetY'] as num?)?.toDouble() ?? 0.0).clamp(-32.0, 32.0),
    );
  }

  EntityCollider clone() => EntityCollider(
        enabled: enabled,
        shape: shape,
        width: width,
        height: height,
        offsetX: offsetX,
        offsetY: offsetY,
      );
}

/// Custom collision zone placed directly on a Scene map (supports custom W x H, circle, slope, triangle).
/// Coordinates and dimensions are stored in game pixels.
class SceneCollisionZone {
  String id;
  CollisionShapeKind shape;
  double x; // top-left in game pixels
  double y; // top-left in game pixels
  double width; // pixels (4..512)
  double height; // pixels (4..512)

  SceneCollisionZone({
    required this.id,
    this.shape = CollisionShapeKind.rect,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'shape': shape.name,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
      };

  factory SceneCollisionZone.fromJson(Map<String, dynamic> json) =>
      SceneCollisionZone(
        id: json['id'] as String? ??
            'col_${DateTime.now().microsecondsSinceEpoch}',
        shape: CollisionShapeKind.values.firstWhere(
          (e) => e.name == (json['shape'] as String? ?? 'rect'),
          orElse: () => CollisionShapeKind.rect,
        ),
        x: (json['x'] as num?)?.toDouble() ?? 0.0,
        y: (json['y'] as num?)?.toDouble() ?? 0.0,
        width: ((json['width'] as num?)?.toDouble() ?? 16.0).clamp(4.0, 512.0),
        height:
            ((json['height'] as num?)?.toDouble() ?? 16.0).clamp(4.0, 512.0),
      );

  SceneCollisionZone clone() => SceneCollisionZone(
        id: id,
        shape: shape,
        x: x,
        y: y,
        width: width,
        height: height,
      );
}
