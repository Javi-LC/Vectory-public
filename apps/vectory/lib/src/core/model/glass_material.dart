import 'vectory_document.dart';

/// Experimental authoring intent, independent of Flutter and raster resources.
final class GlassMaterial {
  factory GlassMaterial({
    double blur = 12,
    double refraction = 10,
    double thickness = 24,
    double reflection = .65,
    ArgbColor tint = const ArgbColor(0x18ffffff),
  }) {
    if (!blur.isFinite ||
        blur < 0 ||
        blur > 32 ||
        !refraction.isFinite ||
        refraction < 0 ||
        refraction > 24 ||
        !thickness.isFinite ||
        thickness < 4 ||
        thickness > 40 ||
        !reflection.isFinite ||
        reflection < 0 ||
        reflection > 1) {
      throw ArgumentError('Invalid glass material');
    }
    return GlassMaterial._(blur, refraction, thickness, reflection, tint);
  }
  const GlassMaterial._(
    this.blur,
    this.refraction,
    this.thickness,
    this.reflection,
    this.tint,
  );
  static const regular = GlassMaterial._(
    12,
    10,
    24,
    .65,
    ArgbColor(0x18ffffff),
  );
  static const clear = GlassMaterial._(3, 14, 20, .8, ArgbColor(0x08ffffff));
  final double blur, refraction, thickness, reflection;
  final ArgbColor tint;
  GlassMaterial copyWith({
    double? blur,
    double? refraction,
    double? thickness,
    double? reflection,
    ArgbColor? tint,
  }) => GlassMaterial(
    blur: blur ?? this.blur,
    refraction: refraction ?? this.refraction,
    thickness: thickness ?? this.thickness,
    reflection: reflection ?? this.reflection,
    tint: tint ?? this.tint,
  );
  @override
  bool operator ==(Object other) =>
      other is GlassMaterial &&
      blur == other.blur &&
      refraction == other.refraction &&
      thickness == other.thickness &&
      reflection == other.reflection &&
      tint == other.tint;
  @override
  int get hashCode =>
      Object.hash(blur, refraction, thickness, reflection, tint);
}
