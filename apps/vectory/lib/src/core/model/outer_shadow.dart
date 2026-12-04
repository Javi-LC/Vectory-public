import 'vectory_document.dart';

enum ShadowKind { traditional, studio, wall }

/// Distance and light direction for a parallel wall behind the object.
final class ShadowWallProjection {
  factory ShadowWallProjection({double separation = 12, double angle = 0}) {
    if (!separation.isFinite ||
        separation < 0 ||
        separation > maximumSeparation ||
        !angle.isFinite ||
        angle < -maximumAngle ||
        angle > maximumAngle) {
      throw ArgumentError('Invalid wall shadow projection');
    }
    return ShadowWallProjection._(separation, angle);
  }

  const ShadowWallProjection._(this.separation, this.angle);
  static const defaults = ShadowWallProjection._(12, 0);
  static const maximumSeparation = 64.0;
  static const maximumAngle = 75.0;

  final double separation;

  /// Degrees from the downward direction; positive projects to the right.
  final double angle;

  ShadowWallProjection copyWith({double? separation, double? angle}) =>
      ShadowWallProjection(
        separation: separation ?? this.separation,
        angle: angle ?? this.angle,
      );

  @override
  bool operator ==(Object other) =>
      other is ShadowWallProjection &&
      separation == other.separation &&
      angle == other.angle;

  @override
  int get hashCode => Object.hash(separation, angle);
}

/// Projection intent in document units. No rendering or platform types.
final class ShadowProjection {
  factory ShadowProjection({
    double length = 96,
    double angle = 0,
    double elevation = 2,
  }) {
    if (!length.isFinite ||
        length < minimumLength ||
        length > maximumLength ||
        !angle.isFinite ||
        angle < -maximumAngle ||
        angle > maximumAngle ||
        !elevation.isFinite ||
        elevation < 0 ||
        elevation > maximumElevation) {
      throw ArgumentError('Invalid shadow projection');
    }
    return ShadowProjection._(length, angle, elevation);
  }

  const ShadowProjection._(this.length, this.angle, this.elevation);
  static const defaults = ShadowProjection._(96, 0, 2);
  static const minimumLength = 1.0;
  static const maximumLength = 400.0;
  static const maximumAngle = 75.0;
  static const maximumElevation = 64.0;

  final double length;

  /// Degrees from the downward direction; positive projects to the right.
  final double angle;
  final double elevation;

  ShadowProjection copyWith({
    double? length,
    double? angle,
    double? elevation,
  }) => ShadowProjection(
    length: length ?? this.length,
    angle: angle ?? this.angle,
    elevation: elevation ?? this.elevation,
  );

  @override
  bool operator ==(Object other) =>
      other is ShadowProjection &&
      length == other.length &&
      angle == other.angle &&
      elevation == other.elevation;
  @override
  int get hashCode => Object.hash(length, angle, elevation);
}

/// Experimental effect intent. Independent of Canvas, widgets and Lab state.
final class OuterShadow {
  OuterShadow({
    this.kind = ShadowKind.traditional,
    this.projection = ShadowProjection.defaults,
    this.wall = ShadowWallProjection.defaults,
    this.color = const ArgbColor(0x66000000),
    this.gradient,
    this.offset = const Vec2(0, 12),
    this.blur = 16,
    this.spread = 0,
    this.enabled = true,
    this.textTarget = TextBorderTarget.glyphs,
  }) {
    if (!offset.x.isFinite ||
        !offset.y.isFinite ||
        offset.x.abs() > 200 ||
        offset.y.abs() > 200 ||
        !blur.isFinite ||
        blur < 0 ||
        blur > maximumBlur ||
        !spread.isFinite ||
        spread < -64 ||
        spread > 128) {
      throw ArgumentError('Invalid outer shadow');
    }
  }
  static const maximumBlur = 128.0;
  final ShadowKind kind;
  final ShadowProjection projection;
  final ShadowWallProjection wall;
  final ArgbColor color;
  final FillGradient? gradient;
  final Vec2 offset;
  final double blur, spread;
  final bool enabled;
  final TextBorderTarget textTarget;
  OuterShadow copyWith({
    ShadowKind? kind,
    ShadowProjection? projection,
    ShadowWallProjection? wall,
    ArgbColor? color,
    FillGradient? gradient,
    bool clearGradient = false,
    Vec2? offset,
    double? blur,
    double? spread,
    bool? enabled,
    TextBorderTarget? textTarget,
  }) => OuterShadow(
    kind: kind ?? this.kind,
    projection: projection ?? this.projection,
    wall: wall ?? this.wall,
    color: color ?? this.color,
    gradient: clearGradient ? null : gradient ?? this.gradient,
    offset: offset ?? this.offset,
    blur: blur ?? this.blur,
    spread: spread ?? this.spread,
    enabled: enabled ?? this.enabled,
    textTarget: textTarget ?? this.textTarget,
  );
  @override
  bool operator ==(Object other) =>
      other is OuterShadow &&
      kind == other.kind &&
      projection == other.projection &&
      wall == other.wall &&
      color == other.color &&
      gradient == other.gradient &&
      offset == other.offset &&
      blur == other.blur &&
      spread == other.spread &&
      enabled == other.enabled &&
      textTarget == other.textTarget;
  @override
  int get hashCode => Object.hash(
    kind,
    projection,
    wall,
    color,
    gradient,
    offset,
    blur,
    spread,
    enabled,
    textTarget,
  );
}
