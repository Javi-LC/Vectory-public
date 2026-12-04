import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:clipper2/clipper2.dart' as clipper;

import '../core/model/outer_shadow.dart';
import '../core/model/text_outline.dart';
import '../core/model/vectory_document.dart';
import 'fill_gradient.dart';
import 'node_border.dart';
import 'studio_shadow.dart';
import 'wall_shadow.dart';

/// Source silhouette, without selection or the current border stack.
Path nodeEffectOutline(DocumentNode node, TextBorderTarget target) {
  final rect = Rect.fromLTWH(
    node.position.x,
    node.position.y,
    node.size.width,
    node.size.height,
  );
  if (node is TextNode && target == TextBorderTarget.glyphs) {
    return borderCanvasPath(textOutlineFor(node), evenOdd: false);
  }
  if (node is RectangleNode) {
    final r = node.cornerRadii.clampedTo(node.size);
    return Path()..addRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(r.topLeft),
        topRight: Radius.circular(r.topRight),
        bottomRight: Radius.circular(r.bottomRight),
        bottomLeft: Radius.circular(r.bottomLeft),
      ),
    );
  }
  if (node is ShapeNode && node.kind != ShapeKind.rectangle) {
    if (node.kind == ShapeKind.ellipse) return Path()..addOval(rect);
    final path = Path();
    for (final (i, p) in node.vertices.indexed) {
      final x = rect.left + p.x * rect.width, y = rect.top + p.y * rect.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path..close();
  }
  return Path()..addRect(rect);
}

/// Prepared vector mask and Paint. Reuse while source/effect are unchanged.
final class OuterShadowDrawing {
  OuterShadowDrawing._(
    this.path,
    this.paint,
    this.parts, [
    this._studio,
    this._wall,
  ]);
  factory OuterShadowDrawing.compile(
    Path source,
    Rect bounds,
    OuterShadow shadow, {
    FillGradient? sourceGradient,
    Rect? sourceFillBounds,
    Float64List? sourceTransform,
  }) {
    if (shadow.kind == ShadowKind.wall) {
      return OuterShadowDrawing._(
        source,
        Paint(),
        3,
        null,
        WallShadowDrawing.compile(
          source,
          shadow,
          sourceGradient: sourceGradient,
          sourceFillBounds: sourceFillBounds ?? bounds,
          sourceTransform: sourceTransform,
        ),
      );
    }
    if (shadow.kind == ShadowKind.studio) {
      return OuterShadowDrawing._(
        source,
        Paint(),
        3,
        StudioShadowDrawing.compile(
          source,
          shadow,
          sourceGradient: sourceGradient,
          sourceFillBounds: sourceFillBounds ?? bounds,
          sourceTransform: sourceTransform,
        ),
      );
    }
    var path = source;
    var parts = 1;
    if (shadow.spread != 0) {
      final contours = <List<clipper.PointD>>[];
      var remaining = 32768;
      for (final metric in source.computeMetrics(forceClosed: true)) {
        if (remaining < 3) break;
        final count = math.max(
          3,
          math.min(remaining, (metric.length / .25).ceil().clamp(3, 8192)),
        );
        remaining -= count;
        contours.add([
          for (var i = 0; i < count; i++)
            if (metric.getTangentForOffset(metric.length * i / count)
                case final t?)
              clipper.PointD(t.position.dx, t.position.dy),
        ]);
      }
      final merged = clipper.Clipper.unionD(
        subject: contours,
        clip: const [],
        fillRule: clipper.FillRule.nonZero,
        precision: 3,
      );
      final grown = clipper.Clipper.inflatePathsD(
        paths: merged,
        delta: shadow.spread,
        joinType: clipper.JoinType.round,
        endType: clipper.EndType.polygon,
        precision: 3,
        arcTolerance: .05,
      );
      path = Path();
      parts = 0;
      for (final contour in grown) {
        if (contour.isEmpty) continue;
        path.moveTo(contour.first.x, contour.first.y);
        parts += contour.length;
        for (final p in contour.skip(1)) {
          path.lineTo(p.x, p.y);
        }
        path.close();
      }
    }
    final offset = Offset(shadow.offset.x, shadow.offset.y);
    final color = Color(shadow.color.value);
    final shaderBounds = bounds
        .inflate(math.max(0, shadow.spread))
        .shift(offset);
    final paint = Paint()
      ..color = shadow.gradient == null
          ? color
          : Color((shadow.color.value & 0xff000000) | 0xffffff)
      ..shader = shadow.gradient == null || shaderBounds.isEmpty
          ? null
          : flutterFillGradient(shadow.gradient!).createShader(shaderBounds);
    if (shadow.blur > 0) {
      paint.maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        Shadow.convertRadiusToSigma(shadow.blur),
      );
    }
    return OuterShadowDrawing._(path.shift(offset), paint, parts);
  }
  final Path path;
  final Paint paint;
  final int parts;
  final StudioShadowDrawing? _studio;
  final WallShadowDrawing? _wall;
  Rect get bounds => _wall?.bounds ?? _studio?.bounds ?? path.getBounds();
  int get approximateBytes =>
      _wall?.approximateBytes ?? _studio?.approximateBytes ?? parts * 16;
  void draw(Canvas canvas) {
    if (_wall case final wall?) {
      wall.draw(canvas);
    } else if (_studio case final studio?) {
      studio.draw(canvas);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  void dispose() {
    _studio?.dispose();
    _wall?.dispose();
  }
}
