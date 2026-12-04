import 'dart:math' as math;
import 'dart:ui';

import 'package:vectory/vectory_effects_lab.dart';

/// Disposable, screen-resolution derivatives of vector effect commands.
/// A refused allocation falls back to the vector drawing, never a smaller image.
final class ShadowRasterCache {
  ShadowRasterCache({required this.byteLimit});
  final int byteLimit;
  static const maxImageBytes = 16 * 1024 * 1024;
  static const maxDimension = 4096;
  final _images = <OuterShadowDrawing, _RasterShadow>{};
  final _failed = <OuterShadowDrawing>{};
  int bytes = 0, hits = 0, misses = 0, bypasses = 0;
  int get entries => _images.length;

  bool draw(Canvas canvas, OuterShadowDrawing drawing, double demand) {
    if (_failed.contains(drawing) ||
        !demand.isFinite ||
        demand <= 0 ||
        demand > 4096) {
      bypasses++;
      return false;
    }
    // Never enlarge a cached effect. Half-octave buckets bound over-resolution.
    final scale = math
        .pow(2, (math.log(demand) / math.ln2 * 2).ceil() / 2)
        .toDouble();
    var raster = _images[drawing];
    if (raster != null && (raster.scale < demand || raster.scale > scale * 2)) {
      remove(drawing);
      raster = null;
    }
    if (raster == null) {
      final bounds = drawing.bounds;
      if (bounds.isEmpty || !bounds.isFinite) return false;
      final left = (bounds.left * scale).floor();
      final top = (bounds.top * scale).floor();
      final width = (bounds.right * scale).ceil() - left;
      final height = (bounds.bottom * scale).ceil() - top;
      final cost = width * height * 4;
      if (width > maxDimension ||
          height > maxDimension ||
          cost > maxImageBytes ||
          bytes + cost > byteLimit) {
        // Do not churn a working set larger than the budget every frame.
        // The host releases obsolete effects before admitting new derivatives.
        bypasses++;
        return false;
      }
      final recorder = PictureRecorder();
      final local = Canvas(recorder)
        ..translate(-left.toDouble(), -top.toDouble())
        ..scale(scale);
      drawing.draw(local);
      final picture = recorder.endRecording();
      try {
        raster = _RasterShadow(
          picture.toImageSync(width, height),
          Rect.fromLTWH(
            left / scale,
            top / scale,
            width / scale,
            height / scale,
          ),
          scale,
          cost,
        );
      } on PictureRasterizationException {
        _failed.add(drawing);
        bypasses++;
        return false;
      } finally {
        picture.dispose();
      }
      _images[drawing] = raster;
      bytes += cost;
      misses++;
    } else {
      hits++;
    }
    try {
      canvas.drawImageRect(
        raster.image,
        Rect.fromLTWH(
          0,
          0,
          raster.image.width.toDouble(),
          raster.image.height.toDouble(),
        ),
        raster.bounds,
        Paint()..filterQuality = FilterQuality.low,
      );
    } on PictureRasterizationException {
      remove(drawing);
      _failed.add(drawing);
      bypasses++;
      return false;
    }
    return true;
  }

  void remove(OuterShadowDrawing drawing) {
    _failed.remove(drawing);
    final raster = _images.remove(drawing);
    if (raster != null) {
      bytes -= raster.bytes;
      raster.image.dispose();
    }
  }

  void dispose() {
    _clearImages();
    _failed.clear();
  }

  void retainOnly(Set<OuterShadowDrawing> visible) {
    for (final drawing
        in _images.keys.where((d) => !visible.contains(d)).toList()) {
      remove(drawing);
    }
  }

  void _clearImages() {
    for (final raster in _images.values) {
      raster.image.dispose();
    }
    _images.clear();
    bytes = 0;
  }
}

final class _RasterShadow {
  const _RasterShadow(this.image, this.bounds, this.scale, this.bytes);
  final Image image;
  final Rect bounds;
  final double scale;
  final int bytes;
}
