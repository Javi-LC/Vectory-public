import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/model/outer_shadow.dart';
import '../core/model/vectory_document.dart';
import 'fill_gradient.dart';

/// A projected cutout, not a 3D scene. All distances are document units.
/// The retained picture contains vector commands, never a resolution-bound image.
final class StudioShadowDrawing {
  StudioShadowDrawing._(this.picture, this.bounds);

  factory StudioShadowDrawing.compile(
    Path source,
    OuterShadow shadow, {
    FillGradient? sourceGradient,
    Rect? sourceFillBounds,
    Float64List? sourceTransform,
  }) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final worldSource = sourceTransform == null
        ? source
        : source.transform(sourceTransform);
    final sourceBounds = worldSource.getBounds();
    var outputBounds = Rect.zero;
    if (shadow.enabled &&
        shadow.color.value >> 24 != 0 &&
        sourceBounds.width > 0 &&
        sourceBounds.height > 0 &&
        sourceBounds.isFinite) {
      final projection = shadow.projection;
      final bottom = sourceBounds.bottom;
      final height = sourceBounds.height;
      final center = sourceBounds.center.dx;
      final length = projection.length;
      final base = bottom + projection.elevation;
      final shear = math.tan(projection.angle * math.pi / 180) * length;

      // A point light above the cutout: its upper edge projects further and
      // slightly wider. Homogeneous coordinates preserve curves and counters.
      const perspective = .18;
      final wY = perspective / height;
      final w0 = 1 - perspective * bottom / height;
      final depthY = -length * (1 - perspective) / height;
      final depth0 = length * (1 - perspective) * bottom / height;
      final shearY = -shear * (1 - perspective) / height;
      final shear0 = shear * (1 - perspective) * bottom / height;
      final matrix = Float64List.fromList([
        1,
        0,
        0,
        0,
        center * wY + shearY,
        base * wY + depthY,
        0,
        wY,
        0,
        0,
        1,
        0,
        center * (w0 - 1) + shear0,
        base * w0 + depth0,
        0,
        w0,
      ]);
      final projected = worldSource.transform(matrix);
      final maskBounds = projected.getBounds();
      final sourcePaint = Paint()..color = const Color(0xffffffff);
      if (sourceGradient != null) {
        sourcePaint
          ..shader = flutterFillGradient(sourceGradient)
              .createShader(sourceFillBounds ?? source.getBounds())
          ..colorFilter = const ColorFilter.mode(
            Color(0xffffffff),
            BlendMode.srcIn,
          );
      }

      // Three overlapping partitions, summing to one before convolution.
      // Distance-dependent sigma approximates the footprint of an area light.
      final softness = shadow.blur;
      final lift = projection.elevation;
      final sigmas = [
        (
          math.max(.55, softness * .045 + lift * .09),
          math.max(.45, softness * .025 + lift * .055),
        ),
        (
          math.max(.8, softness * .29 + lift * .14),
          math.max(.6, softness * .17 + lift * .09),
        ),
        (
          math.max(1.0, softness * .62 + lift * .19),
          math.max(.8, softness * .36 + lift * .12),
        ),
      ];
      outputBounds = maskBounds.inflate(
        4 * math.max(sigmas.last.$1, sigmas.last.$2) + 2,
      );
      // Normalized irradiance of a front-facing studio light: its solid angle
      // falls away from the foot of the cutout. Apply it to source coverage
      // before convolution, so concavities and transparency shape the result.
      final lightHeight = math.max(sourceBounds.width * .75, length * 1.4);
      final lightCenter = Offset(center, base);
      final lightRadius = [
        maskBounds.topLeft,
        maskBounds.topRight,
        maskBounds.bottomLeft,
        maskBounds.bottomRight,
      ].map((corner) => (corner - lightCenter).distance).reduce(math.max);
      final illumination = Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = Gradient.radial(
          lightCenter,
          lightRadius,
          [
            for (var i = 0; i <= 32; i++)
              Color.fromARGB(
                (255 /
                        math.pow(
                          1 + math.pow(lightRadius * i / 32 / lightHeight, 2),
                          1.5,
                        ))
                    .round(),
                255,
                255,
                255,
              ),
          ],
          [for (var i = 0; i <= 32; i++) i / 32],
          TileMode.clamp,
        );

      // Alpha is occlusion coverage, so sum it linearly in isolation. Tinting
      // once afterwards keeps opacity independent of the number of bands.
      // saveLayer bounds alone are hints: explicitly clip so filters cannot
      // allocate/rasterize the whole artboard for every small object.
      canvas.save();
      canvas.clipRect(outputBounds);
      canvas.saveLayer(outputBounds, Paint());
      for (var band = 0; band < 3; band++) {
        final (sigmaX, sigmaY) = sigmas[band];
        final weights = <Color>[];
        final stops = <double>[];
        for (var i = 0; i <= 32; i++) {
          final t = i / 32;
          final coordinate = t * 2;
          final left = coordinate.floor().clamp(0, 1);
          final fraction = coordinate - left;
          final blend = .5 - .5 * math.cos(fraction * math.pi);
          final weight = band == left
              ? 1 - blend
              : band == left + 1
              ? blend
              : 0.0;
          // Perceptual depth attenuation, not a physically calibrated material.
          // It is applied to the geometric mask before blur, not painted on top.
          final irradiance = 1 / math.pow(1 + 1.8 * t, 1.35);
          weights.add(
            Color.fromARGB((255 * weight * irradiance).round(), 255, 255, 255),
          );
          stops.add(t);
        }
        final weightPaint = Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = Gradient.linear(
            Offset(center, base),
            Offset(center, base + length),
            weights,
            stops,
            TileMode.clamp,
          );
        final bandBounds = maskBounds.inflate(4 * math.max(sigmaX, sigmaY) + 2);
        canvas.save();
        canvas.clipRect(bandBounds);
        canvas.saveLayer(
          bandBounds,
          Paint()
            ..blendMode = BlendMode.plus
            ..imageFilter = ImageFilter.blur(
              sigmaX: sigmaX,
              sigmaY: sigmaY,
              tileMode: TileMode.decal,
            ),
        );
        canvas.save();
        canvas.transform(matrix);
        if (sourceTransform != null) canvas.transform(sourceTransform);
        canvas.drawPath(source, sourcePaint);
        canvas.restore();
        canvas.drawRect(bandBounds, weightPaint);
        canvas.drawRect(bandBounds, illumination);
        canvas.restore();
        canvas.restore();
      }
      final tint = Paint()
        ..blendMode = BlendMode.srcIn
        ..color = shadow.gradient == null
            ? Color(shadow.color.value)
            : Color((shadow.color.value & 0xff000000) | 0xffffff);
      if (shadow.gradient != null) {
        tint.shader = flutterFillGradient(shadow.gradient!)
            .createShader(maskBounds);
      }
      canvas.drawRect(outputBounds, tint);
      canvas.restore();
      canvas.restore();
    }
    return StudioShadowDrawing._(recorder.endRecording(), outputBounds);
  }

  final Picture picture;
  final Rect bounds;
  int get approximateBytes => picture.approximateBytesUsed;
  void draw(Canvas canvas) => canvas.drawPicture(picture);
  void dispose() => picture.dispose();
}
