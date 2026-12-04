import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/model/outer_shadow.dart';
import '../core/model/vectory_document.dart';
import 'fill_gradient.dart';

/// A studio-lit cutout raised from a parallel wall. Source coverage is weighted
/// before convolution; empty space and transparent paint never become shadow.
final class WallShadowDrawing {
  WallShadowDrawing._(this.picture, this.bounds);

  factory WallShadowDrawing.compile(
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
      final gap = shadow.wall.separation;
      final angle = shadow.wall.angle * math.pi / 180;
      // Parallel planes under a frontal point light: Q = L + m * (P - L).
      // A distant light keeps enlargement subtle and preserves orientation.
      final lightDistance = math.max(
        256.0,
        math.max(sourceBounds.width, sourceBounds.height) * 3,
      );
      final magnification = lightDistance / (lightDistance - gap);
      final center = sourceBounds.center;
      final displacement = gap * .70 * magnification;
      final dx = math.sin(angle) * displacement;
      final dy = math.cos(angle) * displacement;
      final projection = Float64List.fromList([
        magnification,
        0,
        0,
        0,
        0,
        magnification,
        0,
        0,
        0,
        0,
        1,
        0,
        center.dx * (1 - magnification) + dx,
        center.dy * (1 - magnification) + dy,
        0,
        1,
      ]);
      final maskBounds = worldSource.transform(projection).getBounds();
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

      // A normalized mixture approximates the compact core and broad shoulders
      // of a studio area light. The gap controls geometric penumbra growth.
      // Softness is authoring intent, independent of zoom/raster cache quality.
      final softness = shadow.blur / 24;
      final sigmas = [
        gap * .50 * softness,
        gap * 1.70 * softness,
        gap * 3.50 * softness,
      ];
      const weights = [
        26,
        140,
        89,
      ]; // Exactly 255: opacity does not accumulate.
      // Broader light contributions also travel farther down the wall. A
      // common offset makes a symmetric halo above the source and a short tail.
      final offsets = [
        Offset.zero,
        Offset(math.sin(angle), math.cos(angle)) *
            (gap * 1.50 * magnification * math.min(1.0, softness)),
        Offset(math.sin(angle), math.cos(angle)) *
            (gap * 2.80 * magnification * math.min(1.0, softness)),
      ];
      outputBounds = maskBounds.inflate(4 * sigmas.first + 2);
      for (var i = 1; i < sigmas.length; i++) {
        outputBounds = outputBounds.expandToInclude(
          maskBounds.shift(offsets[i]).inflate(4 * sigmas[i] + 2),
        );
      }

      // An elliptical studio-light footprint, using a smooth inverse-distance
      // profile. Its centre and dimensions track the cutout, not a screen-sized
      // overlay. It attenuates the alpha mask before all three convolutions.
      final lightCenter = Offset(
        maskBounds.center.dx,
        maskBounds.center.dy + maskBounds.height * .20,
      );
      final lightWidth = math.max(8.0, maskBounds.width * .55);
      final lightHeight = math.max(
        8.0,
        math.max(maskBounds.height * .75, maskBounds.width * .25),
      );
      final normalizedRadius =
          [
                maskBounds.topLeft,
                maskBounds.topRight,
                maskBounds.bottomLeft,
                maskBounds.bottomRight,
              ]
              .map(
                (p) => math.sqrt(
                  math.pow((p.dx - lightCenter.dx) / lightWidth, 2) +
                      math.pow((p.dy - lightCenter.dy) / lightHeight, 2),
                ),
              )
              .reduce(math.max);
      final illumination = Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = Gradient.radial(
          Offset.zero,
          normalizedRadius,
          [
            for (var i = 0; i <= 32; i++)
              Color.fromARGB(
                (255 /
                        math.pow(
                          1 + math.pow(normalizedRadius * i / 32, 2),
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
          Float64List.fromList([
            lightWidth,
            0,
            0,
            0,
            0,
            lightHeight,
            0,
            0,
            0,
            0,
            1,
            0,
            lightCenter.dx,
            lightCenter.dy,
            0,
            1,
          ]),
        );

      canvas.save();
      canvas.clipRect(outputBounds);
      canvas.saveLayer(outputBounds, Paint());
      for (var i = 0; i < sigmas.length; i++) {
        final sigma = sigmas[i];
        final localBandBounds = maskBounds.inflate(4 * sigma + 2);
        final bandBounds = localBandBounds.shift(offsets[i]);
        canvas.save();
        canvas.clipRect(bandBounds);
        canvas.saveLayer(
          bandBounds,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = Color.fromARGB(weights[i], 255, 255, 255)
            ..imageFilter = sigma == 0
                ? null
                : ImageFilter.blur(
                    sigmaX: sigma,
                    sigmaY: sigma,
                    tileMode: TileMode.decal,
                  ),
        );
        canvas.translate(offsets[i].dx, offsets[i].dy);
        canvas.save();
        canvas.transform(projection);
        if (sourceTransform != null) canvas.transform(sourceTransform);
        canvas.drawPath(source, sourcePaint);
        canvas.restore();
        canvas.drawRect(localBandBounds, illumination);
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
    return WallShadowDrawing._(recorder.endRecording(), outputBounds);
  }

  final Picture picture;
  final Rect bounds;
  int get approximateBytes => picture.approximateBytesUsed;
  void draw(Canvas canvas) => canvas.drawPicture(picture);
  void dispose() => picture.dispose();
}
