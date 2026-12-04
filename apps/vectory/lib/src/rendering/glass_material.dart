import 'dart:math' as math;
import 'dart:ui';

import '../core/model/glass_material.dart';

void _validateShape(RRect shape) {
  final radii = [
    shape.tlRadius,
    shape.trRadius,
    shape.blRadius,
    shape.brRadius,
  ];
  if (!shape.outerRect.isFinite ||
      shape.outerRect.isEmpty ||
      radii.any(
        (radius) =>
            !radius.x.isFinite ||
            radius.x < 0 ||
            radius.x != radius.y ||
            radius != radii.first,
      )) {
    throw ArgumentError(
      'Glass supports uniform circular rounded rectangles only',
    );
  }
}

/// Indicates an explicit admission failure, never a silent low-resolution image.
final class GlassRasterLimit implements Exception {
  const GlassRasterLimit(this.bytes);
  final int bytes;
  @override
  String toString() =>
      'El cristal supera el presupuesto de resolución. Reduce el zoom o el desenfoque.';
}

/// Two bounded backdrop derivatives. The host's revision must describe every
/// preceding layer; the glass itself and foreground overlays are excluded.
final class GlassBackdrop {
  GlassBackdrop({
    this.byteLimit = 48 * 1024 * 1024,
    this.maximumImageBytes = 16 * 1024 * 1024,
    this.maximumDimension = 4096,
  });
  final int maximumImageBytes, maximumDimension;
  final int byteLimit;
  Image? _sharp, _blurred;
  Object? _revision;
  double _scale = 0, _blur = -1;
  Rect bounds = Rect.zero;
  int bytes = 0, generations = 0, hits = 0;
  Image get sharp => _sharp!;
  Image get blurred => _blurred ?? _sharp!;
  double get scale => _scale;
  void prepare(
    Picture content,
    Object revision,
    RRect shape,
    GlassMaterial material,
    double demand, {
    int reservedBytes = 0,
  }) {
    _validateShape(shape);
    if (!demand.isFinite ||
        demand <= 0 ||
        !shape.outerRect.isFinite ||
        shape.outerRect.isEmpty) {
      throw ArgumentError('Invalid glass geometry/scale');
    }
    final scale = math
        .pow(math.sqrt2, (math.log(demand) / math.log(math.sqrt2)).ceil())
        .toDouble();
    final support = shape.outerRect.inflate(
      4 * material.blur + material.refraction + 2,
    );
    if (_sharp != null &&
        _revision == revision &&
        _scale == scale &&
        _blur == material.blur &&
        bounds.contains(support.topLeft) &&
        bounds.contains(support.bottomRight)) {
      hits++;
      return;
    }
    // Overscan permits small material movements without rebuilding the backdrop.
    final region = support.inflate(32);
    final pixels = Rect.fromLTRB(
      (region.left * scale).floorToDouble(),
      (region.top * scale).floorToDouble(),
      (region.right * scale).ceilToDouble(),
      (region.bottom * scale).ceilToDouble(),
    );
    final width = pixels.width.toInt(), height = pixels.height.toInt();
    final imageBytes = width * height * 4;
    final requested = imageBytes * (material.blur == 0 ? 1 : 2);
    // Account for the old derivatives during atomic replacement as well.
    // Native filter scratch surfaces and driver allocations are not included.
    if (width > maximumDimension ||
        height > maximumDimension ||
        imageBytes > maximumImageBytes ||
        requested + bytes + reservedBytes > byteLimit) {
      throw GlassRasterLimit(requested);
    }
    final world = Rect.fromLTRB(
      pixels.left / scale,
      pixels.top / scale,
      pixels.right / scale,
      pixels.bottom / scale,
    );
    Image raster({required bool blur}) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(scale);
      canvas.translate(-world.left, -world.top);
      canvas.clipRect(world);
      if (blur) {
        canvas.saveLayer(
          world,
          Paint()
            ..imageFilter = ImageFilter.blur(
              sigmaX: material.blur,
              sigmaY: material.blur,
              tileMode: TileMode.decal,
            ),
        );
      }
      canvas.drawPicture(content);
      if (blur) canvas.restore();
      final picture = recorder.endRecording();
      try {
        return picture.toImageSync(width, height);
      } finally {
        picture.dispose();
      }
    }

    Image? nextSharp, nextBlurred;
    try {
      nextSharp = raster(blur: false);
      if (material.blur > 0) nextBlurred = raster(blur: true);
    } catch (_) {
      nextSharp?.dispose();
      nextBlurred?.dispose();
      rethrow;
    }
    _sharp?.dispose();
    _blurred?.dispose();
    _sharp = nextSharp;
    _blurred = nextBlurred;
    _revision = revision;
    _scale = scale;
    _blur = material.blur;
    bounds = world;
    bytes = requested;
    generations++;
  }

  void dispose() {
    _sharp?.dispose();
    _blurred?.dispose();
    _sharp = null;
    _blurred = null;
    _revision = null;
    bounds = Rect.zero;
    bytes = 0;
    _scale = 0;
    _blur = -1;
  }
}

/// Retained optical surface of a vector path, independent of its position and
/// material. Native Gaussian alpha supplies local edge normals, including holes.
/// The vector path remains the exact clipping reference, not this derivative.
final class GlassPathSurface {
  GlassPathSurface(
    Path source, {
    int byteLimit = 4 * 1024 * 1024,
    double rasterScale = 2,
    int maximumDimension = 2048,
  }) : path = Path.from(source) {
    final rect = path.getBounds();
    if (!rect.isFinite ||
        rect.isEmpty ||
        !rasterScale.isFinite ||
        rasterScale <= 0) {
      throw ArgumentError('Empty glass path');
    }
    final region = rect.inflate(4 * sigma + 2);
    bounds = Rect.fromLTRB(
      region.left.floorToDouble(),
      region.top.floorToDouble(),
      region.right.ceilToDouble(),
      region.bottom.ceilToDouble(),
    );
    final width = (bounds.width * rasterScale).ceil(),
        height = (bounds.height * rasterScale).ceil();
    bytes = width * height * 4;
    if (width > maximumDimension ||
        height > maximumDimension ||
        bytes > byteLimit) {
      throw GlassRasterLimit(bytes);
    }
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(rasterScale)
      ..translate(-bounds.left, -bounds.top);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xffffffff)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, sigma),
    );
    final picture = recorder.endRecording();
    try {
      image = picture.toImageSync(width, height);
    } finally {
      picture.dispose();
    }
  }
  static const sigma = 4.0;
  final Path path;
  late final Rect bounds;
  late final int bytes;
  late final Image image;
  void dispose() => image.dispose();
}

/// Paint.shader works on both Skia and Impeller; ImageFilter.shader does not.
final class GlassMaterialDrawing {
  GlassMaterialDrawing(FragmentProgram program)
    : _shader = program.fragmentShader();
  final FragmentShader _shader;
  void draw(
    Canvas canvas,
    RRect shape,
    GlassMaterial material,
    GlassBackdrop backdrop, {
    Offset light = const Offset(-.5, -.866),
    double opacity = 1,
  }) {
    _validateShape(shape);
    if (!light.dx.isFinite || !light.dy.isFinite || light.distance < .0001) {
      throw ArgumentError('Invalid glass light direction');
    }
    _configure(
      shape.outerRect,
      math.min(shape.tlRadiusX, math.min(shape.width, shape.height) / 2),
      material,
      backdrop,
      light,
    );
    _shader.setFloat(23, opacity);
    _shader.setFloat(22, 0);
    _shader.setImageSampler(
      2,
      backdrop.sharp,
      filterQuality: FilterQuality.low,
    );
    // Replace the sampled prefix instead of compositing it a second time. This
    // avoids doubling backdrop alpha in transparent exports.
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = _shader
        ..blendMode = BlendMode.src,
    );
  }

  void _configure(
    Rect rect,
    double radius,
    GlassMaterial material,
    GlassBackdrop backdrop,
    Offset light, {
    Offset textureShift = Offset.zero,
  }) {
    if (!light.dx.isFinite || !light.dy.isFinite || light.distance < .0001) {
      throw ArgumentError('Invalid glass light direction');
    }
    final tint = Color(material.tint.value);
    final values = [
      backdrop.bounds.left + textureShift.dx,
      backdrop.bounds.top + textureShift.dy,
      backdrop.bounds.width,
      backdrop.bounds.height,
      rect.center.dx,
      rect.center.dy,
      rect.width / 2,
      rect.height / 2,
      radius,
      material.refraction,
      material.thickness,
      material.reflection,
      tint.r,
      tint.g,
      tint.b,
      tint.a,
      light.dx,
      light.dy,
      0.0,
      0.0,
      1.0,
      1.0,
    ];
    for (var i = 0; i < values.length; i++) {
      _shader.setFloat(i, values[i]);
    }
    _shader.setImageSampler(
      0,
      backdrop.sharp,
      filterQuality: FilterQuality.low,
    );
    _shader.setImageSampler(
      1,
      backdrop.blurred,
      filterQuality: FilterQuality.low,
    );
  }

  void drawPath(
    Canvas canvas,
    GlassPathSurface surface,
    GlassMaterial material,
    GlassBackdrop backdrop, {
    Offset light = const Offset(-.5, -.866),
    Offset position = Offset.zero,
    Offset backdropShift = Offset.zero,
    double opacity = 1,
  }) {
    _configure(
      surface.path.getBounds(),
      0,
      material,
      backdrop,
      light,
      textureShift: backdropShift - position,
    );
    _shader.setFloat(23, opacity);
    final region = surface.bounds;
    for (final (i, value) in [
      region.left,
      region.top,
      region.width,
      region.height,
    ].indexed) {
      _shader.setFloat(18 + i, value);
    }
    _shader.setFloat(22, GlassPathSurface.sigma);
    _shader.setImageSampler(2, surface.image, filterQuality: FilterQuality.low);
    canvas.save();
    try {
      canvas.translate(position.dx, position.dy);
      canvas.drawPath(
        surface.path,
        Paint()
          ..shader = _shader
          ..blendMode = BlendMode.src,
      );
    } finally {
      canvas.restore();
    }
  }

  void dispose() => _shader.dispose();
}
