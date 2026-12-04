import 'dart:math' as math;

import 'glass_material.dart';
import 'image_texture.dart';
import 'border_geometry.dart';
import 'text_block_format.dart';

export 'image_texture.dart';
export 'text_block_format.dart';

enum TextureFillMode { stretch, tile }

enum TextureScaleMode { fit, numeric }

/// One non-destructive image fill. Numeric scale is a multiplier of the
/// source image's native dimensions in document units; fit keeps the full
/// source visible in one repeated tile.
final class ImageTextureLayer {
  static const maximumLayers = 32;

  const ImageTextureLayer({
    required this.texture,
    this.mode = TextureFillMode.stretch,
    this.scaleMode = TextureScaleMode.fit,
    this.scale = 1,
    this.opacity = 1,
  }) : assert(scale > 0 && scale <= 64),
       assert(opacity >= 0 && opacity <= 1);
  final ImageTexture texture;
  final TextureFillMode mode;
  final TextureScaleMode scaleMode;
  final double scale;
  final double opacity;
  @override
  bool operator ==(Object other) =>
      other is ImageTextureLayer &&
      texture == other.texture &&
      mode == other.mode &&
      scaleMode == other.scaleMode &&
      scale == other.scale &&
      opacity == other.opacity;
  @override
  int get hashCode => Object.hash(texture, mode, scaleMode, scale, opacity);
}

final class Vec2 {
  const Vec2(this.x, this.y);

  final double x;
  final double y;

  Vec2 operator +(Vec2 other) => Vec2(x + other.x, y + other.y);
  Vec2 operator -(Vec2 other) => Vec2(x - other.x, y - other.y);

  @override
  bool operator ==(Object other) =>
      other is Vec2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

final class Size2 {
  const Size2(this.width, this.height)
    : assert(width >= 0),
      assert(height >= 0);

  final double width;
  final double height;

  @override
  bool operator ==(Object other) =>
      other is Size2 && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);
}

final class ArgbColor {
  const ArgbColor(this.value) : assert(value >= 0), assert(value <= 0xffffffff);

  final int value;

  @override
  bool operator ==(Object other) => other is ArgbColor && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

enum GradientKind { linear, radial, angular }

final class GradientStop {
  const GradientStop(this.position, this.color);
  final double position;
  final ArgbColor color;
  @override
  bool operator ==(Object other) =>
      other is GradientStop &&
      other.position == position &&
      other.color == color;
  @override
  int get hashCode => Object.hash(position, color);
}

/// Coordinates and radius are normalized to the object's unrotated bounds.
final class FillGradient {
  FillGradient({
    required this.kind,
    required List<GradientStop> stops,
    this.angle = 0,
    this.center = const Vec2(.5, .5),
    this.radius = .5,
  }) : stops = List.unmodifiable(stops) {
    if (stops.length < 2 ||
        stops.length > 32 ||
        !angle.isFinite ||
        !center.x.isFinite ||
        !center.y.isFinite ||
        center.x < 0 ||
        center.x > 1 ||
        center.y < 0 ||
        center.y > 1 ||
        !radius.isFinite ||
        radius <= 0 ||
        radius > 2) {
      throw ArgumentError('Invalid gradient geometry or stop count');
    }
    double previous = -1;
    for (final stop in stops) {
      if (!stop.position.isFinite ||
          stop.position < previous ||
          stop.position < 0 ||
          stop.position > 1) {
        throw ArgumentError('Gradient stops must be ordered within 0..1');
      }
      previous = stop.position;
    }
  }
  final GradientKind kind;
  final List<GradientStop> stops;
  final double angle;
  final Vec2 center;
  final double radius;
  FillGradient copyWith({
    GradientKind? kind,
    List<GradientStop>? stops,
    double? angle,
    Vec2? center,
    double? radius,
  }) => FillGradient(
    kind: kind ?? this.kind,
    stops: stops ?? this.stops,
    angle: angle ?? this.angle,
    center: center ?? this.center,
    radius: radius ?? this.radius,
  );
  @override
  bool operator ==(Object other) =>
      other is FillGradient &&
      other.kind == kind &&
      _listEquals(other.stops, stops) &&
      other.angle == angle &&
      other.center == center &&
      other.radius == radius;
  @override
  int get hashCode =>
      Object.hash(kind, Object.hashAll(stops), angle, center, radius);
}

FillGradient? gradientOf(DocumentNode node) => switch (node) {
  RectangleNode() => node.gradient,
  ShapeNode() => node.gradient,
  TextNode() => node.gradient,
  _ => null,
};

ImageTexture? textureOf(DocumentNode node) => switch (node) {
  RectangleNode() => node.texture,
  ShapeNode() => node.texture,
  TextNode() => node.texture,
  _ => null,
};

List<ImageTextureLayer> textureLayersOf(DocumentNode node) => switch (node) {
  RectangleNode() => _layers(node.textureLayers, node.texture),
  ShapeNode() => _layers(node.textureLayers, node.texture),
  TextNode() => _layers(node.textureLayers, node.texture),
  _ => const [],
};

List<ImageTextureLayer> _layers(
  List<ImageTextureLayer> layers,
  ImageTexture? legacy,
) => layers.isNotEmpty
    ? layers
    : legacy == null
    ? const []
    : [ImageTextureLayer(texture: legacy)];

DocumentNode withTextureLayers(
  DocumentNode node,
  List<ImageTextureLayer> layers,
) => switch (node) {
  RectangleNode() => node.copyWith(textureLayers: layers, clearTexture: true),
  ShapeNode() => node.copyWith(textureLayers: layers, clearTexture: true),
  TextNode() => node.copyWith(textureLayers: layers, clearTexture: true),
  _ => node,
};

DocumentNode withImageTexture(
  DocumentNode node,
  ImageTexture? texture,
) => switch (node) {
  RectangleNode() => node.copyWith(
    texture: texture,
    clearTexture: texture == null,
  ),
  ShapeNode() => node.copyWith(texture: texture, clearTexture: texture == null),
  TextNode() => node.copyWith(texture: texture, clearTexture: texture == null),
  _ => node,
};

/// Returns every image resource use in document order, including shared uses.
Iterable<ImageTexture> imageTexturesOfDocument(VectoryDocument document) sync* {
  Iterable<ImageTexture> visit(DocumentNode node) sync* {
    if (node case ImageNode(:final image)) yield image;
    for (final layer in textureLayersOf(node)) {
      yield layer.texture;
    }
    for (final border in bordersOf(node)) {
      for (final layer in border.textureLayers) {
        yield layer.texture;
      }
    }
    if (node case GroupNode(:final children)) {
      for (final child in children) {
        yield* visit(child);
      }
    }
  }

  for (final artboard in document.artboards) {
    for (final node in artboard.nodes) {
      yield* visit(node);
    }
  }
}

DocumentNode withGradient(DocumentNode node, FillGradient? gradient) =>
    switch (node) {
      RectangleNode() => node.copyWith(
        gradient: gradient,
        clearGradient: gradient == null,
      ),
      ShapeNode() => node.copyWith(
        gradient: gradient,
        clearGradient: gradient == null,
      ),
      TextNode() => node.copyWith(
        gradient: gradient,
        clearGradient: gradient == null,
      ),
      _ => node,
    };

enum BorderLineStyle { solid, dashed, dotted }

enum BorderAlignment { inside, center, outside }

enum TextBorderTarget { glyphs, frame }

enum BorderCap { flat, round }

enum NodeBorderSide { top, right, bottom, left }

final class BorderWidths {
  const BorderWidths({
    required this.top,
    required this.right,
    required this.bottom,
    required this.left,
  });
  const BorderWidths.all(double value)
    : top = value,
      right = value,
      bottom = value,
      left = value;
  final double top;
  final double right;
  final double bottom;
  final double left;
  bool get isUniform => top == right && top == bottom && top == left;
  double get maximum => math.max(math.max(top, right), math.max(bottom, left));
  double at(NodeBorderSide side) => switch (side) {
    NodeBorderSide.top => top,
    NodeBorderSide.right => right,
    NodeBorderSide.bottom => bottom,
    NodeBorderSide.left => left,
  };
  BorderWidths withSide(NodeBorderSide side, double value) => BorderWidths(
    top: side == NodeBorderSide.top ? value : top,
    right: side == NodeBorderSide.right ? value : right,
    bottom: side == NodeBorderSide.bottom ? value : bottom,
    left: side == NodeBorderSide.left ? value : left,
  );
  @override
  bool operator ==(Object other) =>
      other is BorderWidths &&
      top == other.top &&
      right == other.right &&
      bottom == other.bottom &&
      left == other.left;
  @override
  int get hashCode => Object.hash(top, right, bottom, left);
}

/// Widths are document units. A zero side is retained and paints no border.
final class NodeBorder {
  NodeBorder({
    this.color = const ArgbColor(0xff222222),
    this.widths = const BorderWidths.all(1),
    this.style = BorderLineStyle.solid,
    this.alignment = BorderAlignment.inside,
    this.gradient,
    this.texture,
    this.textureLayers = const [],
    this.includeBaseColor = false,
    this.textTarget = TextBorderTarget.frame,
    this.density = 1,
    this.dashLength = 3,
    this.gapLength = 2,
    BorderCap? cap,
  }) : cap =
           cap ??
           (style == BorderLineStyle.dotted
               ? BorderCap.round
               : BorderCap.flat) {
    if (!density.isFinite ||
        density < .25 ||
        density > 4 ||
        !dashLength.isFinite ||
        dashLength < .25 ||
        dashLength > 20 ||
        !gapLength.isFinite ||
        gapLength < .25 ||
        gapLength > 20) {
      throw ArgumentError('Invalid border pattern');
    }
    for (final side in NodeBorderSide.values) {
      final width = widths.at(side);
      if (!width.isFinite || width < 0 || width > maximumWidth) {
        throw ArgumentError.value(width, 'width', 'Expected 0..$maximumWidth');
      }
    }
  }
  static const maximumWidth = 1024.0;
  final ArgbColor color;
  final BorderWidths widths;
  final BorderLineStyle style;
  final BorderAlignment alignment;
  final FillGradient? gradient;
  final ImageTexture? texture;
  final List<ImageTextureLayer> textureLayers;
  final bool includeBaseColor;
  final TextBorderTarget textTarget;
  final double density, dashLength, gapLength;
  final BorderCap cap;
  NodeBorder copyWith({
    ArgbColor? color,
    BorderWidths? widths,
    BorderLineStyle? style,
    BorderAlignment? alignment,
    FillGradient? gradient,
    bool clearGradient = false,
    ImageTexture? texture,
    bool clearTexture = false,
    List<ImageTextureLayer>? textureLayers,
    bool? includeBaseColor,
    TextBorderTarget? textTarget,
    double? density,
    double? dashLength,
    double? gapLength,
    BorderCap? cap,
  }) => NodeBorder(
    color: color ?? this.color,
    widths: widths ?? this.widths,
    style: style ?? this.style,
    alignment: alignment ?? this.alignment,
    gradient: clearGradient ? null : gradient ?? this.gradient,
    texture: clearTexture ? null : texture ?? this.texture,
    textureLayers: textureLayers ?? this.textureLayers,
    includeBaseColor: includeBaseColor ?? this.includeBaseColor,
    textTarget: textTarget ?? this.textTarget,
    density: density ?? this.density,
    dashLength: dashLength ?? this.dashLength,
    gapLength: gapLength ?? this.gapLength,
    cap: cap ?? this.cap,
  );
  @override
  bool operator ==(Object other) =>
      other is NodeBorder &&
      color == other.color &&
      widths == other.widths &&
      style == other.style &&
      alignment == other.alignment &&
      gradient == other.gradient &&
      texture == other.texture &&
      _listEquals(textureLayers, other.textureLayers) &&
      includeBaseColor == other.includeBaseColor &&
      textTarget == other.textTarget &&
      density == other.density &&
      dashLength == other.dashLength &&
      gapLength == other.gapLength &&
      cap == other.cap;
  @override
  int get hashCode => Object.hash(
    color,
    widths,
    style,
    alignment,
    gradient,
    texture,
    Object.hashAll(textureLayers),
    includeBaseColor,
    textTarget,
    density,
    dashLength,
    gapLength,
    cap,
  );
}

NodeBorder? borderOf(DocumentNode node) => switch (node) {
  RectangleNode() => node.border,
  ShapeNode() => node.border,
  TextNode() => node.border,
  _ => null,
};

final class BorderStack {
  const BorderStack.empty() : values = const [];
  BorderStack(Iterable<NodeBorder> borders)
    : values = List.unmodifiable(borders) {
    if (values.length > maximumBorders) throw ArgumentError('Too many borders');
  }
  static const maximumBorders = 32;
  final List<NodeBorder> values;
  @override
  bool operator ==(Object other) =>
      other is BorderStack &&
      values.length == other.values.length &&
      Iterable<int>.generate(values.length)
          .every((i) => values[i] == other.values[i]);
  @override
  int get hashCode => Object.hashAll(values);
}

BorderStack borderStackOf(DocumentNode node) {
  final stack = switch (node) {
    RectangleNode() => node.borderStack,
    ShapeNode() => node.borderStack,
    TextNode() => node.borderStack,
    _ => const BorderStack.empty(),
  };
  if (stack.values.isNotEmpty) return stack;
  final first = borderOf(node);
  return first == null ? const BorderStack.empty() : BorderStack([first]);
}

List<NodeBorder> bordersOf(DocumentNode node) => borderStackOf(node).values;

bool supportsBorderSides(DocumentNode node, [NodeBorder? border]) =>
    node is RectangleNode ||
    (node is TextNode &&
        (border?.textTarget ?? TextBorderTarget.frame) ==
            TextBorderTarget.frame) ||
    (node is ShapeNode && node.kind == ShapeKind.rectangle);

DocumentNode withBorders(DocumentNode node, Iterable<NodeBorder> borders) {
  final stack = BorderStack(borders);
  if (stack.values.any(
    (b) => !b.widths.isUniform && !supportsBorderSides(node, b),
  )) {
    throw ArgumentError('This contour requires a uniform border width');
  }
  return switch (node) {
    RectangleNode() => node.copyWith(borderStack: stack, clearBorder: true),
    ShapeNode() => node.copyWith(borderStack: stack, clearBorder: true),
    TextNode() => node.copyWith(borderStack: stack, clearBorder: true),
    _ => node,
  };
}

DocumentNode withBorder(DocumentNode node, NodeBorder? border) =>
    withBorders(node, border == null ? const [] : [border]);

/// The base fill alpha also supplies the editor's object opacity.
ArgbColor effectiveBorderColor(DocumentNode node, NodeBorder border) {
  final base = switch (node) {
    RectangleNode() => node.fill,
    ShapeNode() => node.fill,
    TextNode() => node.color,
    _ => const ArgbColor(0xffffffff),
  };
  final alpha =
      (((base.value >> 24) & 255) * ((border.color.value >> 24) & 255) / 255)
          .round();
  return ArgbColor((alpha << 24) | (border.color.value & 0xffffff));
}

enum NodeCorner { topLeft, topRight, bottomRight, bottomLeft }

final class CornerRadii {
  const CornerRadii({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  const CornerRadii.all(double radius)
    : topLeft = radius,
      topRight = radius,
      bottomRight = radius,
      bottomLeft = radius;

  final double topLeft;
  final double topRight;
  final double bottomRight;
  final double bottomLeft;

  bool get isUniform =>
      topLeft == topRight && topLeft == bottomRight && topLeft == bottomLeft;

  double at(NodeCorner corner) => switch (corner) {
    NodeCorner.topLeft => topLeft,
    NodeCorner.topRight => topRight,
    NodeCorner.bottomRight => bottomRight,
    NodeCorner.bottomLeft => bottomLeft,
  };

  CornerRadii withCorner(NodeCorner corner, double radius) => CornerRadii(
    topLeft: corner == NodeCorner.topLeft ? radius : topLeft,
    topRight: corner == NodeCorner.topRight ? radius : topRight,
    bottomRight: corner == NodeCorner.bottomRight ? radius : bottomRight,
    bottomLeft: corner == NodeCorner.bottomLeft ? radius : bottomLeft,
  );

  CornerRadii clampedTo(Size2 size) {
    final maximum = math.min(size.width, size.height) / 2;
    return CornerRadii(
      topLeft: topLeft.clamp(0.0, maximum),
      topRight: topRight.clamp(0.0, maximum),
      bottomRight: bottomRight.clamp(0.0, maximum),
      bottomLeft: bottomLeft.clamp(0.0, maximum),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CornerRadii &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomRight == bottomRight &&
      other.bottomLeft == bottomLeft;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);
}

final class NodeBounds {
  const NodeBounds(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
}

Vec2 rotateOffset(Vec2 offset, double angle) {
  if (angle == 0) return offset;
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  return Vec2(
    offset.x * cosine - offset.y * sine,
    offset.x * sine + offset.y * cosine,
  );
}

sealed class DocumentNode {
  const DocumentNode({
    required this.id,
    required this.name,
    required this.position,
    required this.size,
    this.rotationRadians = 0,
    this.visible = true,
    this.locked = false,
    this.glass,
  });

  final String id;
  final String name;
  final Vec2 position;
  final Size2 size;
  final double rotationRadians;
  final bool visible;
  final bool locked;
  final GlassMaterial? glass;

  Vec2 get center =>
      Vec2(position.x + size.width / 2, position.y + size.height / 2);

  NodeBounds get unrotatedVisualBounds {
    final outsets = _borderOutsets(this);
    return NodeBounds(
      position.x - outsets.left,
      position.y - outsets.top,
      size.width + outsets.left + outsets.right,
      size.height + outsets.top + outsets.bottom,
    );
  }

  NodeBounds get worldBounds {
    if (rotationRadians == 0) return unrotatedVisualBounds;
    final outsets = _borderOutsets(this);
    final left = -size.width / 2 - outsets.left;
    final top = -size.height / 2 - outsets.top;
    final right = size.width / 2 + outsets.right;
    final bottom = size.height / 2 + outsets.bottom;
    final corners = [
      for (final local in [
        Vec2(left, top),
        Vec2(right, top),
        Vec2(right, bottom),
        Vec2(left, bottom),
      ])
        center + rotateOffset(local, rotationRadians),
    ];
    final minX = corners.map((point) => point.x).reduce(math.min);
    final minY = corners.map((point) => point.y).reduce(math.min);
    final maxX = corners.map((point) => point.x).reduce(math.max);
    final maxY = corners.map((point) => point.y).reduce(math.max);
    return NodeBounds(minX, minY, maxX - minX, maxY - minY);
  }

  Vec2 localToWorld(Vec2 localOffset) =>
      center + rotateOffset(localOffset, rotationRadians);

  Vec2 worldToLocal(Vec2 point) =>
      rotateOffset(point - center, -rotationRadians);

  DocumentNode movedTo(Vec2 position);
  DocumentNode withLayerState({bool? visible, bool? locked});

  bool contains(Vec2 point) {
    if (rotationRadians == 0) {
      return point.x >= position.x &&
          point.y >= position.y &&
          point.x <= position.x + size.width &&
          point.y <= position.y + size.height;
    }
    final local = worldToLocal(point);
    return local.x >= -size.width / 2 &&
        local.y >= -size.height / 2 &&
        local.x <= size.width / 2 &&
        local.y <= size.height / 2;
  }
}

/// Raster resource node with its source bytes embedded for portable documents.
final class ImageNode extends DocumentNode {
  const ImageNode({
    required super.id,
    required super.name,
    required super.position,
    required super.size,
    required this.image,
    this.opacity = 1,
    super.rotationRadians,
    super.visible,
    super.locked,
  }) : assert(opacity >= 0 && opacity <= 1);

  final ImageTexture image;
  final double opacity;

  @override
  ImageNode movedTo(Vec2 position) => copyWith(position: position);

  @override
  ImageNode withLayerState({bool? visible, bool? locked}) =>
      copyWith(visible: visible, locked: locked);

  ImageNode copyWith({
    String? id,
    String? name,
    Vec2? position,
    Size2? size,
    double? rotationRadians,
    bool? visible,
    bool? locked,
    double? opacity,
  }) => ImageNode(
    id: id ?? this.id,
    name: name ?? this.name,
    position: position ?? this.position,
    size: size ?? this.size,
    image: image,
    opacity: opacity ?? this.opacity,
    rotationRadians: rotationRadians ?? this.rotationRadians,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
  );

  @override
  bool operator ==(Object other) =>
      other is ImageNode &&
      other.id == id &&
      other.name == name &&
      other.position == position &&
      other.size == size &&
      other.image == image &&
      other.opacity == opacity &&
      other.rotationRadians == rotationRadians &&
      other.visible == visible &&
      other.locked == locked;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    position,
    size,
    image,
    opacity,
    rotationRadians,
    visible,
    locked,
  );
}

enum ShapeKind { rectangle, ellipse, triangle, star }

/// Filled 2D primitives share the same bounds/transform contract as rectangles.
/// Geometry is framework-independent and retained by every document command.
final class ShapeNode extends DocumentNode {
  const ShapeNode({
    required super.id,
    required super.name,
    required super.position,
    required super.size,
    required this.kind,
    required this.fill,
    this.gradient,
    this.texture,
    this.textureLayers = const [],
    this.includeBaseColor = false,
    super.glass,
    NodeBorder? border,
    this.borderStack = const BorderStack.empty(),
    super.rotationRadians,
    super.visible,
    super.locked,
    // Keep the public legacy border parameter alongside ordered stacks.
    // ignore: prefer_initializing_formals
  }) : _border = border;

  final ShapeKind kind;
  final FillGradient? gradient;
  final ImageTexture? texture;
  final List<ImageTextureLayer> textureLayers;
  final bool includeBaseColor;
  final NodeBorder? _border;
  final BorderStack borderStack;
  NodeBorder? get border => borderStack.values.firstOrNull ?? _border;
  final ArgbColor fill;

  ShapeNode copyWith({
    String? id,
    FillGradient? gradient,
    bool clearGradient = false,
    ImageTexture? texture,
    bool clearTexture = false,
    List<ImageTextureLayer>? textureLayers,
    bool? includeBaseColor,
    GlassMaterial? glass,
    bool clearGlass = false,
    NodeBorder? border,
    BorderStack? borderStack,
    bool clearBorder = false,
    String? name,
    Vec2? position,
    Size2? size,
    ArgbColor? fill,
    double? rotationRadians,
    bool? visible,
    bool? locked,
  }) => ShapeNode(
    id: id ?? this.id,
    gradient: clearGradient ? null : gradient ?? this.gradient,
    texture: clearTexture ? null : texture ?? this.texture,
    textureLayers: textureLayers ?? this.textureLayers,
    includeBaseColor: includeBaseColor ?? this.includeBaseColor,
    glass: clearGlass ? null : glass ?? this.glass,
    border: clearBorder ? null : border ?? _border,
    borderStack:
        borderStack ??
        (clearBorder || border != null
            ? const BorderStack.empty()
            : this.borderStack),
    name: name ?? this.name,
    position: position ?? this.position,
    size: size ?? this.size,
    kind: kind,
    fill: fill ?? this.fill,
    rotationRadians: rotationRadians ?? this.rotationRadians,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
  );

  @override
  ShapeNode movedTo(Vec2 position) => copyWith(position: position);
  @override
  ShapeNode withLayerState({bool? visible, bool? locked}) =>
      copyWith(visible: visible, locked: locked);

  /// Normalized polygon vertices shared by hit testing, PNG and SVG. Ellipses
  /// use the analytical ellipse; rectangles remain RectangleNode for radii.
  List<Vec2> get vertices => switch (kind) {
    ShapeKind.triangle => const [Vec2(.5, 0), Vec2(1, 1), Vec2(0, 1)],
    ShapeKind.star => _starVertices,
    _ => const [Vec2(0, 0), Vec2(1, 0), Vec2(1, 1), Vec2(0, 1)],
  };

  static final List<Vec2> _starVertices = List.unmodifiable([
    for (var i = 0; i < 10; i++)
      Vec2(
        .5 + math.cos(-math.pi / 2 + i * math.pi / 5) * (i.isEven ? .5 : .22),
        .5 + math.sin(-math.pi / 2 + i * math.pi / 5) * (i.isEven ? .5 : .22),
      ),
  ]);

  @override
  bool contains(Vec2 point) {
    final local = worldToLocal(point);
    final x = local.x / size.width + .5;
    final y = local.y / size.height + .5;
    if (kind == ShapeKind.ellipse) {
      return (x - .5) * (x - .5) * 4 + (y - .5) * (y - .5) * 4 <= 1;
    }
    final polygon = vertices;
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final a = polygon[i], b = polygon[j];
      if ((a.y > y) != (b.y > y) &&
          x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x) {
        inside = !inside;
      }
    }
    return inside;
  }

  @override
  bool operator ==(Object other) =>
      other is ShapeNode &&
      other.id == id &&
      other.gradient == gradient &&
      other.texture == texture &&
      _listEquals(other.textureLayers, textureLayers) &&
      other.includeBaseColor == includeBaseColor &&
      other.glass == glass &&
      borderStackOf(other) == borderStackOf(this) &&
      other.name == name &&
      other.position == position &&
      other.size == size &&
      other.kind == kind &&
      other.fill == fill &&
      other.rotationRadians == rotationRadians &&
      other.visible == visible &&
      other.locked == locked;
  @override
  int get hashCode => Object.hash(
    gradient,
    texture,
    Object.hashAll(textureLayers),
    includeBaseColor,
    glass,
    borderStackOf(this),
    id,
    name,
    position,
    size,
    kind,
    fill,
    rotationRadians,
    visible,
    locked,
  );
}

final class RectangleNode extends DocumentNode {
  const RectangleNode({
    required super.id,
    required super.name,
    required super.position,
    required super.size,
    super.rotationRadians,
    super.visible,
    super.locked,
    required this.fill,
    this.gradient,
    this.texture,
    this.textureLayers = const [],
    this.includeBaseColor = false,
    super.glass,
    NodeBorder? border,
    this.borderStack = const BorderStack.empty(),
    this.cornerRadii = const CornerRadii.all(0),
    // Keep the public legacy border parameter alongside ordered stacks.
    // ignore: prefer_initializing_formals
  }) : _border = border;

  final FillGradient? gradient;
  final ImageTexture? texture;
  final List<ImageTextureLayer> textureLayers;
  final bool includeBaseColor;
  final NodeBorder? _border;
  final BorderStack borderStack;
  NodeBorder? get border => borderStack.values.firstOrNull ?? _border;
  final ArgbColor fill;
  final CornerRadii cornerRadii;
  double get cornerRadius => cornerRadii.topLeft;

  RectangleNode copyWith({
    String? id,
    FillGradient? gradient,
    bool clearGradient = false,
    ImageTexture? texture,
    bool clearTexture = false,
    List<ImageTextureLayer>? textureLayers,
    bool? includeBaseColor,
    GlassMaterial? glass,
    bool clearGlass = false,
    NodeBorder? border,
    BorderStack? borderStack,
    bool clearBorder = false,
    String? name,
    Vec2? position,
    Size2? size,
    double? rotationRadians,
    ArgbColor? fill,
    double? cornerRadius,
    CornerRadii? cornerRadii,
    bool? visible,
    bool? locked,
  }) => RectangleNode(
    id: id ?? this.id,
    gradient: clearGradient ? null : gradient ?? this.gradient,
    texture: clearTexture ? null : texture ?? this.texture,
    textureLayers: textureLayers ?? this.textureLayers,
    includeBaseColor: includeBaseColor ?? this.includeBaseColor,
    glass: clearGlass ? null : glass ?? this.glass,
    border: clearBorder ? null : border ?? _border,
    borderStack:
        borderStack ??
        (clearBorder || border != null
            ? const BorderStack.empty()
            : this.borderStack),
    name: name ?? this.name,
    position: position ?? this.position,
    size: size ?? this.size,
    rotationRadians: rotationRadians ?? this.rotationRadians,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    fill: fill ?? this.fill,
    cornerRadii:
        cornerRadii ??
        (cornerRadius == null
            ? this.cornerRadii
            : CornerRadii.all(cornerRadius)),
  );

  @override
  RectangleNode movedTo(Vec2 position) => copyWith(position: position);

  @override
  RectangleNode withLayerState({bool? visible, bool? locked}) =>
      copyWith(visible: visible, locked: locked);

  @override
  bool operator ==(Object other) =>
      other is RectangleNode &&
      other.id == id &&
      other.gradient == gradient &&
      other.texture == texture &&
      _listEquals(other.textureLayers, textureLayers) &&
      other.includeBaseColor == includeBaseColor &&
      other.glass == glass &&
      borderStackOf(other) == borderStackOf(this) &&
      other.name == name &&
      other.position == position &&
      other.size == size &&
      other.rotationRadians == rotationRadians &&
      other.visible == visible &&
      other.locked == locked &&
      other.fill == fill &&
      other.cornerRadii == cornerRadii;

  @override
  int get hashCode => Object.hash(
    gradient,
    texture,
    Object.hashAll(textureLayers),
    includeBaseColor,
    glass,
    borderStackOf(this),
    id,
    name,
    position,
    size,
    rotationRadians,
    visible,
    locked,
    fill,
    cornerRadii,
  );
}

final class TextNode extends DocumentNode {
  const TextNode({
    required super.id,
    required super.name,
    required super.position,
    required super.size,
    super.rotationRadians,
    super.visible,
    super.locked,
    required this.text,
    required this.color,
    this.gradient,
    this.texture,
    this.textureLayers = const [],
    this.includeBaseColor = false,
    super.glass,
    NodeBorder? border,
    this.borderStack = const BorderStack.empty(),
    required this.fontSize,
    this.format,
    // Keep the public legacy border parameter alongside ordered stacks.
    // ignore: prefer_initializing_formals
  }) : _border = border;

  final String text;
  final FillGradient? gradient;
  final ImageTexture? texture;
  final List<ImageTextureLayer> textureLayers;
  final bool includeBaseColor;
  final NodeBorder? _border;
  final BorderStack borderStack;
  NodeBorder? get border => borderStack.values.firstOrNull ?? _border;
  final ArgbColor color;
  final double fontSize;
  final TextBlockFormat? format;
  bool get canFormatText =>
      glass == null &&
      !bordersOf(this).any((border) => border.textTarget == TextBorderTarget.glyphs);

  TextNode copyWith({
    String? id,
    FillGradient? gradient,
    bool clearGradient = false,
    ImageTexture? texture,
    bool clearTexture = false,
    List<ImageTextureLayer>? textureLayers,
    bool? includeBaseColor,
    GlassMaterial? glass,
    bool clearGlass = false,
    NodeBorder? border,
    BorderStack? borderStack,
    bool clearBorder = false,
    String? name,
    Vec2? position,
    Size2? size,
    double? rotationRadians,
    String? text,
    ArgbColor? color,
    double? fontSize,
    TextBlockFormat? format,
    bool clearFormat = false,
    bool? visible,
    bool? locked,
  }) => TextNode(
    id: id ?? this.id,
    gradient: clearGradient ? null : gradient ?? this.gradient,
    texture: clearTexture ? null : texture ?? this.texture,
    textureLayers: textureLayers ?? this.textureLayers,
    includeBaseColor: includeBaseColor ?? this.includeBaseColor,
    glass: clearGlass ? null : glass ?? this.glass,
    border: clearBorder ? null : border ?? _border,
    borderStack:
        borderStack ??
        (clearBorder || border != null
            ? const BorderStack.empty()
            : this.borderStack),
    name: name ?? this.name,
    position: position ?? this.position,
    size: size ?? this.size,
    rotationRadians: rotationRadians ?? this.rotationRadians,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    text: text ?? this.text,
    color: color ?? this.color,
    fontSize: fontSize ?? this.fontSize,
    format: clearFormat ? null : format ?? this.format,
  );

  @override
  TextNode movedTo(Vec2 position) => copyWith(position: position);

  @override
  TextNode withLayerState({bool? visible, bool? locked}) =>
      copyWith(visible: visible, locked: locked);

  @override
  bool operator ==(Object other) =>
      other is TextNode &&
      other.id == id &&
      other.gradient == gradient &&
      other.texture == texture &&
      _listEquals(other.textureLayers, textureLayers) &&
      other.includeBaseColor == includeBaseColor &&
      other.glass == glass &&
      borderStackOf(other) == borderStackOf(this) &&
      other.name == name &&
      other.position == position &&
      other.size == size &&
      other.rotationRadians == rotationRadians &&
      other.visible == visible &&
      other.locked == locked &&
      other.text == text &&
      other.color == color &&
      other.fontSize == fontSize &&
      other.format == format;

  @override
  int get hashCode => Object.hash(
    gradient,
    texture,
    Object.hashAll(textureLayers),
    includeBaseColor,
    glass,
    borderStackOf(this),
    id,
    name,
    position,
    size,
    rotationRadians,
    visible,
    locked,
    text,
    color,
    fontSize,
    format,
  );
}

bool supportsTextBorder(DocumentNode node, NodeBorder border) =>
    node is! TextNode ||
    node.format == null ||
    border.textTarget == TextBorderTarget.frame;

final class GroupNode extends DocumentNode {
  GroupNode({
    required super.id,
    required super.name,
    required List<DocumentNode> children,
    super.visible,
    super.locked,
  }) : children = List.unmodifiable(children),
       super(position: _groupPosition(children), size: _groupSize(children));

  final List<DocumentNode> children;

  GroupNode copyWith({
    String? id,
    String? name,
    List<DocumentNode>? children,
    bool? visible,
    bool? locked,
  }) => GroupNode(
    id: id ?? this.id,
    name: name ?? this.name,
    children: children ?? this.children,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
  );

  @override
  GroupNode withLayerState({bool? visible, bool? locked}) =>
      copyWith(visible: visible, locked: locked);

  @override
  GroupNode movedTo(Vec2 position) {
    final delta = position - this.position;
    return copyWith(
      children: [
        for (final child in children) child.movedTo(child.position + delta),
      ],
    );
  }

  @override
  bool contains(Vec2 point) => children.any((child) => child.contains(point));

  @override
  bool operator ==(Object other) =>
      other is GroupNode &&
      other.id == id &&
      other.name == name &&
      other.visible == visible &&
      other.locked == locked &&
      _listEquals(other.children, children);

  @override
  int get hashCode =>
      Object.hash(id, name, visible, locked, Object.hashAll(children));
}

final class NodeLocation {
  const NodeLocation({
    required this.artboardId,
    required this.parentNodeId,
    required this.index,
  });

  final String artboardId;
  final String? parentNodeId;
  final int index;

  @override
  bool operator ==(Object other) =>
      other is NodeLocation &&
      other.artboardId == artboardId &&
      other.parentNodeId == parentNodeId &&
      other.index == index;

  @override
  int get hashCode => Object.hash(artboardId, parentNodeId, index);
}

final class Artboard {
  Artboard({
    required this.id,
    required this.name,
    required this.size,
    required this.background,
    required List<DocumentNode> nodes,
  }) : nodes = List.unmodifiable(nodes) {
    final ids = <String>{};
    for (final nodeId in _nodeIds(nodes)) {
      if (!ids.add(nodeId)) {
        throw ArgumentError.value(nodeId, 'nodes', 'duplicate node id');
      }
    }
  }

  final String id;
  final String name;
  final Size2 size;
  final ArgbColor background;
  final List<DocumentNode> nodes;

  DocumentNode? nodeById(String id) => _nodeById(nodes, id);

  /// Parent flags restrict descendants without overwriting their own flags.
  ({bool visible, bool locked})? layerStateOf(String nodeId) =>
      _layerStateOf(nodes, nodeId);

  NodeLocation? locateNode(String nodeId) {
    return _locateNode(nodes, nodeId, artboardId: id, parentNodeId: null);
  }

  DocumentNode? hitTest(Vec2 point) {
    for (final node in nodes.reversed) {
      final hit = _hitTestNode(node, point);
      if (hit != null) {
        return hit;
      }
    }
    return null;
  }

  Artboard replaceNode(DocumentNode replacement) {
    if (nodeById(replacement.id) == null) {
      throw StateError('Unknown node: ${replacement.id}');
    }
    return Artboard(
      id: id,
      name: name,
      size: size,
      background: background,
      nodes: _replaceNode(nodes, replacement),
    );
  }

  Artboard insertNode(DocumentNode node, {String? parentNodeId, int? index}) {
    final existingIds = _nodeIds(nodes).toSet();
    final incomingIds = <String>{};
    for (final nodeId in _nodeIds([node])) {
      if (!incomingIds.add(nodeId) || existingIds.contains(nodeId)) {
        throw StateError('Duplicate node id: $nodeId');
      }
    }
    if (parentNodeId == null) {
      final insertionIndex = index ?? nodes.length;
      if (insertionIndex < 0 || insertionIndex > nodes.length) {
        throw RangeError.range(insertionIndex, 0, nodes.length, 'index');
      }
      final nextNodes = nodes.toList()..insert(insertionIndex, node);
      return _copyWithNodes(nextNodes);
    }
    final parent = nodeById(parentNodeId);
    if (parent is! GroupNode) {
      throw StateError('Unknown group: $parentNodeId');
    }
    final insertionIndex = index ?? parent.children.length;
    if (insertionIndex < 0 || insertionIndex > parent.children.length) {
      throw RangeError.range(
        insertionIndex,
        0,
        parent.children.length,
        'index',
      );
    }
    final children = parent.children.toList()..insert(insertionIndex, node);
    return replaceNode(parent.copyWith(children: children));
  }

  Artboard removeNode(String nodeId) {
    if (nodeById(nodeId) == null) {
      throw StateError('Unknown node: $nodeId');
    }
    return _copyWithNodes(_removeNode(nodes, nodeId));
  }

  Artboard moveNode({
    required String nodeId,
    required String? targetParentNodeId,
    required int targetIndex,
  }) {
    final source = locateNode(nodeId);
    final node = nodeById(nodeId);
    if (source == null || node == null) {
      throw StateError('Unknown node: $nodeId');
    }
    if (targetParentNodeId == nodeId ||
        (node is GroupNode &&
            _nodeById(node.children, targetParentNodeId ?? '') != null)) {
      throw StateError('A group cannot be moved inside itself');
    }
    final withoutNode = removeNode(nodeId);
    return withoutNode.insertNode(
      node,
      parentNodeId: targetParentNodeId,
      index: targetIndex,
    );
  }

  Artboard _copyWithNodes(List<DocumentNode> nextNodes) {
    return Artboard(
      id: id,
      name: name,
      size: size,
      background: background,
      nodes: nextNodes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Artboard &&
      other.id == id &&
      other.name == name &&
      other.size == size &&
      other.background == background &&
      _listEquals(other.nodes, nodes);

  @override
  int get hashCode =>
      Object.hash(id, name, size, background, Object.hashAll(nodes));
}

final class VectoryDocument {
  VectoryDocument({
    required this.id,
    required this.revision,
    required List<Artboard> artboards,
  }) : artboards = List.unmodifiable(artboards) {
    if (artboards.isEmpty) {
      throw ArgumentError.value(artboards, 'artboards', 'must not be empty');
    }
    final artboardIds = <String>{};
    final nodeIds = <String>{};
    for (final artboard in artboards) {
      if (!artboardIds.add(artboard.id)) {
        throw ArgumentError.value(
          artboard.id,
          'artboards',
          'duplicate artboard id',
        );
      }
      for (final nodeId in _nodeIds(artboard.nodes)) {
        if (!nodeIds.add(nodeId)) {
          throw ArgumentError.value(nodeId, 'artboards', 'duplicate node id');
        }
      }
    }
  }

  static const currentFormatVersion = 11;

  final String id;
  final int revision;
  final List<Artboard> artboards;

  Artboard get activeArtboard => artboards.first;

  DocumentNode? nodeById(String id) {
    for (final artboard in artboards) {
      final node = artboard.nodeById(id);
      if (node != null) {
        return node;
      }
    }
    return null;
  }

  Artboard? artboardById(String id) {
    for (final artboard in artboards) {
      if (artboard.id == id) {
        return artboard;
      }
    }
    return null;
  }

  VectoryDocument replaceNode(
    DocumentNode replacement, {
    bool incrementRevision = true,
  }) {
    final nextArtboards = <Artboard>[];
    var replacementCount = 0;
    for (final artboard in artboards) {
      if (artboard.nodeById(replacement.id) != null) {
        replacementCount++;
        nextArtboards.add(artboard.replaceNode(replacement));
      } else {
        nextArtboards.add(artboard);
      }
    }
    if (replacementCount == 0) {
      throw StateError('Unknown node: ${replacement.id}');
    }
    if (replacementCount > 1) {
      throw StateError('Duplicate node id: ${replacement.id}');
    }
    return VectoryDocument(
      id: id,
      revision: incrementRevision ? revision + 1 : revision,
      artboards: nextArtboards,
    );
  }

  VectoryDocument insertNode({
    required String artboardId,
    required DocumentNode node,
    String? parentNodeId,
    int? index,
  }) {
    if (nodeById(node.id) != null) {
      throw StateError('Duplicate node id: ${node.id}');
    }
    if (artboardById(artboardId) == null) {
      throw StateError('Unknown artboard: $artboardId');
    }
    return VectoryDocument(
      id: id,
      revision: revision + 1,
      artboards: [
        for (final artboard in artboards)
          if (artboard.id == artboardId)
            artboard.insertNode(node, parentNodeId: parentNodeId, index: index)
          else
            artboard,
      ],
    );
  }

  VectoryDocument removeNode({
    required String artboardId,
    required String nodeId,
  }) {
    final artboard = artboardById(artboardId);
    if (artboard == null) {
      throw StateError('Unknown artboard: $artboardId');
    }
    if (artboard.nodeById(nodeId) == null) {
      throw StateError('Unknown node: $nodeId');
    }
    return VectoryDocument(
      id: id,
      revision: revision + 1,
      artboards: [
        for (final candidate in artboards)
          if (candidate.id == artboardId)
            candidate.removeNode(nodeId)
          else
            candidate,
      ],
    );
  }

  NodeLocation? locateNode(String nodeId) {
    for (final artboard in artboards) {
      final location = artboard.locateNode(nodeId);
      if (location != null) {
        return location;
      }
    }
    return null;
  }

  VectoryDocument moveNode({
    required String artboardId,
    required String nodeId,
    required String? targetParentNodeId,
    required int targetIndex,
  }) {
    final artboard = artboardById(artboardId);
    if (artboard == null) {
      throw StateError('Unknown artboard: $artboardId');
    }
    final moved = artboard.moveNode(
      nodeId: nodeId,
      targetParentNodeId: targetParentNodeId,
      targetIndex: targetIndex,
    );
    return VectoryDocument(
      id: id,
      revision: revision + 1,
      artboards: [
        for (final candidate in artboards)
          if (candidate.id == artboardId) moved else candidate,
      ],
    );
  }

  static VectoryDocument sample() {
    return VectoryDocument(
      id: 'document-1',
      revision: 0,
      artboards: [
        Artboard(
          id: 'artboard-1',
          name: 'Composición',
          size: const Size2(800, 600),
          background: const ArgbColor(0xfff7f8fc),
          nodes: const [
            RectangleNode(
              id: 'shape-1',
              name: 'Tarjeta',
              position: Vec2(190, 170),
              size: Size2(420, 250),
              fill: ArgbColor(0xff6c63ff),
              cornerRadii: CornerRadii.all(32),
            ),
            TextNode(
              id: 'text-1',
              name: 'Título',
              position: Vec2(255, 265),
              size: Size2(290, 70),
              text: 'Vectory',
              color: ArgbColor(0xffffffff),
              fontSize: 52,
            ),
          ],
        ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VectoryDocument &&
      other.id == id &&
      other.revision == revision &&
      _listEquals(other.artboards, artboards);

  @override
  int get hashCode => Object.hash(id, revision, Object.hashAll(artboards));
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

DocumentNode? _nodeById(List<DocumentNode> nodes, String id) {
  for (final node in nodes) {
    if (node.id == id) {
      return node;
    }
    if (node case GroupNode(:final children)) {
      final nested = _nodeById(children, id);
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

Iterable<String> _nodeIds(List<DocumentNode> nodes) sync* {
  for (final node in nodes) {
    yield node.id;
    if (node case GroupNode(:final children)) {
      yield* _nodeIds(children);
    }
  }
}

NodeLocation? _locateNode(
  List<DocumentNode> nodes,
  String id, {
  required String artboardId,
  required String? parentNodeId,
}) {
  for (var index = 0; index < nodes.length; index++) {
    final node = nodes[index];
    if (node.id == id) {
      return NodeLocation(
        artboardId: artboardId,
        parentNodeId: parentNodeId,
        index: index,
      );
    }
    if (node case GroupNode(:final children)) {
      final nested = _locateNode(
        children,
        id,
        artboardId: artboardId,
        parentNodeId: node.id,
      );
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

DocumentNode? _hitTestNode(DocumentNode node, Vec2 point) {
  if (!node.visible || node.locked) return null;
  if (node case GroupNode(:final children)) {
    for (final child in children.reversed) {
      final hit = _hitTestNode(child, point);
      if (hit != null) {
        return hit;
      }
    }
    return null;
  }
  return node.contains(point) || borderContainsNode(node, point) ? node : null;
}

BorderWidths _borderOutsets(DocumentNode node) {
  var top = 0.0, right = 0.0, bottom = 0.0, left = 0.0;
  for (final border in bordersOf(node)) {
    if (effectiveBorderColor(node, border).value >> 24 == 0) continue;
    final factor = switch (border.alignment) {
      BorderAlignment.inside => 0.0,
      BorderAlignment.center => .5,
      BorderAlignment.outside => 1.0,
    };
    top += border.widths.top * factor;
    right += border.widths.right * factor;
    bottom += border.widths.bottom * factor;
    left += border.widths.left * factor;
  }
  return BorderWidths(top: top, right: right, bottom: bottom, left: left);
}

({bool visible, bool locked})? _layerStateOf(
  List<DocumentNode> nodes,
  String nodeId, {
  bool parentVisible = true,
  bool parentLocked = false,
}) {
  for (final node in nodes) {
    final visible = parentVisible && node.visible;
    final locked = parentLocked || node.locked;
    if (node.id == nodeId) return (visible: visible, locked: locked);
    if (node case GroupNode(:final children)) {
      final state = _layerStateOf(
        children,
        nodeId,
        parentVisible: visible,
        parentLocked: locked,
      );
      if (state != null) return state;
    }
  }
  return null;
}

List<DocumentNode> _replaceNode(
  List<DocumentNode> nodes,
  DocumentNode replacement,
) {
  return [
    for (final node in nodes)
      if (node.id == replacement.id)
        replacement
      else if (node case GroupNode(:final children))
        node.copyWith(children: _replaceNode(children, replacement))
      else
        node,
  ];
}

List<DocumentNode> _removeNode(List<DocumentNode> nodes, String nodeId) {
  return [
    for (final node in nodes)
      if (node.id != nodeId)
        if (node case GroupNode(:final children))
          node.copyWith(children: _removeNode(children, nodeId))
        else
          node,
  ];
}

Vec2 _groupPosition(List<DocumentNode> children) {
  if (children.isEmpty) {
    return const Vec2(0, 0);
  }
  var minX = children.first.worldBounds.left;
  var minY = children.first.worldBounds.top;
  for (final child in children.skip(1)) {
    if (child.worldBounds.left < minX) minX = child.worldBounds.left;
    if (child.worldBounds.top < minY) minY = child.worldBounds.top;
  }
  return Vec2(minX, minY);
}

Size2 _groupSize(List<DocumentNode> children) {
  if (children.isEmpty) {
    return const Size2(0, 0);
  }
  final position = _groupPosition(children);
  var maxX = position.x;
  var maxY = position.y;
  for (final child in children) {
    final right = child.worldBounds.right;
    final bottom = child.worldBounds.bottom;
    if (right > maxX) maxX = right;
    if (bottom > maxY) maxY = bottom;
  }
  return Size2(maxX - position.x, maxY - position.y);
}

/// A material replaces only the visible fill; the original fill is retained.
DocumentNode withGlass(DocumentNode node, GlassMaterial? glass) =>
    switch (node) {
      ImageNode() => node,
      RectangleNode() => node.copyWith(glass: glass, clearGlass: glass == null),
      ShapeNode() => node.copyWith(glass: glass, clearGlass: glass == null),
      TextNode() => node.copyWith(glass: glass, clearGlass: glass == null),
      GroupNode() => node,
    };
