import 'dart:collection';

import 'package:flutter/material.dart';

import '../core/model/border_geometry.dart';
import '../core/model/vectory_document.dart';
import '../core/model/text_outline.dart';
import 'fill_gradient.dart';
import 'document_image_cache.dart';

final _drawings = LinkedHashMap<DocumentNode, _NodeBorderDrawing>.identity();
int _drawingParts = 0;
const _maximumEntries = 256;
const _maximumParts = 131072;

/// Immutable nodes retain derived vector paths across camera repaints. Both
/// entry count and path/dot count are bounded; no resources enter the document.
void paintNodeBorder(
  Canvas canvas,
  DocumentNode node, {
  DocumentImageCache? imageCache,
}) {
  if (bordersOf(node).isEmpty) return;
  _drawingFor(node).paint(canvas, imageCache: imageCache);
}

Path? nodeTextOutlinePath(TextNode node) =>
    hasGlyphBorders(node) && textOutlineFontReady
    ? _drawingFor(node).textOutline
    : null;

_NodeBorderDrawing _drawingFor(DocumentNode node) {
  var drawing = _drawings.remove(node);
  if (drawing == null) {
    drawing = _compileBorder(node);
    _drawingParts += drawing.parts;
  }
  _drawings[node] = drawing;
  while (_drawings.length > _maximumEntries || _drawingParts > _maximumParts) {
    final removed = _drawings.remove(_drawings.keys.first)!;
    _drawingParts -= removed.parts;
  }
  return drawing;
}

@visibleForTesting
void paintNodeBorderUncached(Canvas canvas, DocumentNode node) =>
    _compileBorder(node).paint(canvas);

@visibleForTesting
void clearNodeBorderPaintCache() {
  _drawings.clear();
  _drawingParts = 0;
}

@visibleForTesting
({int entries, int parts}) get nodeBorderPaintCacheSize =>
    (entries: _drawings.length, parts: _drawingParts);

_NodeBorderDrawing _compileBorder(DocumentNode node) => _NodeBorderDrawing(
  layers: [
    for (final layer in nodeBorderGeometries(node))
      _compileLayer(node, layer.border, layer.geometry),
  ],
  textParts: node is TextNode && hasGlyphBorders(node) && textOutlineFontReady
      ? textOutlineFor(node).commands.length
      : 0,
  textOutline: node is TextNode && hasGlyphBorders(node) && textOutlineFontReady
      ? borderCanvasPath(textOutlineFor(node), evenOdd: false)
      : null,
);

_BorderDrawing _compileLayer(
  DocumentNode node,
  NodeBorder border,
  BorderGeometry geometry,
) {
  final parts =
      (geometry.fill?.commands.length ?? 0) +
      (geometry.clip?.commands.length ?? 0) +
      geometry.strokes.fold<int>(
        0,
        (count, stroke) =>
            count +
            (stroke.clip?.commands.length ?? 0) +
            (border.style == BorderLineStyle.solid
                ? stroke.path.commands.length
                : border.style == BorderLineStyle.dotted
                ? stroke.dots.length
                : stroke.dashes.fold<int>(
                    0,
                    (sum, path) => sum + path.commands.length,
                  )),
      );
  final color = effectiveBorderColor(node, border);
  if (color.value >> 24 == 0 &&
      border.texture == null &&
      border.textureLayers.isEmpty) {
    return const _BorderDrawing();
  }
  final gradient = border.gradient;
  final bounds = Rect.fromLTWH(
    node.position.x,
    node.position.y,
    node.size.width,
    node.size.height,
  );
  final fillPaint = Paint()
    ..color = Color(
      gradient == null ? color.value : (color.value & 0xff000000) | 0xffffff,
    )
    ..shader = gradient == null || bounds.isEmpty
        ? null
        : flutterFillGradient(gradient).createShader(bounds);
  Rect? textureBounds;
  if (border.texture != null || border.textureLayers.isNotEmpty) {
    final visual = node.unrotatedVisualBounds;
    textureBounds = Rect.fromLTWH(
      visual.left,
      visual.top,
      visual.width,
      visual.height,
    );
  }
  if (geometry.fill case final fill?) {
    return _BorderDrawing(
      fill: borderCanvasPath(fill),
      fillPaint: fillPaint,
      texture: border.texture,
      textureLayers: border.textureLayers.isNotEmpty
          ? border.textureLayers
          : border.texture == null
          ? const []
          : [ImageTextureLayer(texture: border.texture!)],
      includeBaseColor: border.includeBaseColor,
      textureBounds: textureBounds,
      parts: parts,
    );
  }
  final strokes = <_BorderStrokeDrawing>[];
  for (final stroke in geometry.strokes) {
    final paths = <Path>[];
    final dots = <Offset>[];
    final paint = Paint()
      ..color = fillPaint.color
      ..shader = fillPaint.shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = stroke.cap == BorderCap.round
          ? StrokeCap.round
          : StrokeCap.butt;
    if (border.style == BorderLineStyle.dotted) {
      paint.style = PaintingStyle.fill;
      dots.addAll([for (final p in stroke.dots) Offset(p.x, p.y)]);
    } else {
      final path = borderCanvasPath(stroke.path);
      if (border.style == BorderLineStyle.solid) {
        paths.add(path);
      } else {
        paths.addAll(stroke.dashes.map(borderCanvasPath));
      }
    }
    strokes.add(
      _BorderStrokeDrawing(
        clip: stroke.clip == null ? null : borderCanvasPath(stroke.clip!),
        paint: paint,
        paths: paths,
        dots: dots,
        radius: stroke.width / 2,
        roundDots: stroke.cap == BorderCap.round,
      ),
    );
  }
  return _BorderDrawing(
    parts: parts,
    fillPaint: fillPaint,
    clip: geometry.clip == null ? null : borderCanvasPath(geometry.clip!),
    strokes: strokes,
    texture: border.texture,
    textureLayers: border.textureLayers.isNotEmpty
        ? border.textureLayers
        : border.texture == null
        ? const []
        : [ImageTextureLayer(texture: border.texture!)],
    includeBaseColor: border.includeBaseColor,
    textureBounds: textureBounds,
  );
}

final class _NodeBorderDrawing {
  const _NodeBorderDrawing({
    required this.layers,
    this.textOutline,
    this.textParts = 0,
  });
  final List<_BorderDrawing> layers;
  final Path? textOutline;
  final int textParts;
  int get parts =>
      1 + textParts + layers.fold(0, (count, layer) => count + layer.parts);
  void paint(Canvas canvas, {DocumentImageCache? imageCache}) {
    for (final layer in layers) {
      layer.paint(canvas, imageCache);
    }
  }
}

final class _BorderDrawing {
  const _BorderDrawing({
    this.fill,
    this.fillPaint,
    this.clip,
    this.strokes = const [],
    this.parts = 0,
    this.texture,
    this.textureBounds,
    this.textureLayers = const [],
    this.includeBaseColor = false,
  });
  final Path? fill, clip;
  final Paint? fillPaint;
  final List<_BorderStrokeDrawing> strokes;
  final int parts;
  final ImageTexture? texture;
  final Rect? textureBounds;
  final List<ImageTextureLayer> textureLayers;
  final bool includeBaseColor;
  void paint(Canvas canvas, DocumentImageCache? imageCache) {
    if (textureLayers.isNotEmpty) {
      final base = fillPaint!;
      final opacity = base.color.a;
      if (opacity == 0) return;
      final composite =
          opacity < 1 && (textureLayers.length > 1 || includeBaseColor);
      if (composite) {
        canvas.saveLayer(
          textureBounds ?? fill?.getBounds() ?? Rect.zero,
          Paint()..color = Colors.white.withValues(alpha: opacity),
        );
      }
      final paintOpacity = composite ? 1.0 : opacity;
      if (includeBaseColor) {
        final basePaint = Paint.from(base)
          ..color = Color(0xff000000 | (base.color.toARGB32() & 0x00ffffff));
        _paintWith(canvas, basePaint, null, paintOpacity);
      }
      for (final layer in textureLayers) {
        final image = imageCache?.imageFor(layer.texture);
        if (image != null && textureBounds != null && !textureBounds!.isEmpty) {
          _paintWith(
            canvas,
            Paint()..color = Colors.white.withValues(alpha: layer.opacity),
            imageTextureLayerShader(
              image,
              textureBounds!,
              layer,
              sourceSize: imageCache?.sourceSizeFor(layer.texture),
            ),
            paintOpacity,
          );
        }
      }
      if (composite) canvas.restore();
      return;
    }
    final asset = texture;
    final bounds = textureBounds;
    final image = asset == null ? null : imageCache?.imageFor(asset);
    final shader = image == null || bounds == null || bounds.isEmpty
        ? null
        : imageTextureShader(image, bounds);
    Paint paintWithTexture(Paint paint) => shader == null
        ? paint
        : (Paint.from(paint)
            ..color = Colors.white.withValues(alpha: paint.color.a)
            ..shader = shader);
    if (fill != null) {
      canvas.drawPath(fill!, paintWithTexture(fillPaint!));
      return;
    }
    if (strokes.isEmpty) return;
    canvas.save();
    if (clip != null) canvas.clipPath(clip!);
    for (final stroke in strokes) {
      final paint = paintWithTexture(stroke.paint);
      canvas.save();
      if (stroke.clip != null) canvas.clipPath(stroke.clip!);
      for (final path in stroke.paths) {
        canvas.drawPath(path, paint);
      }
      for (final dot in stroke.dots) {
        if (stroke.roundDots) {
          canvas.drawCircle(dot, stroke.radius, paint);
        } else {
          canvas.drawRect(
            Rect.fromCircle(center: dot, radius: stroke.radius),
            paint,
          );
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintWith(Canvas canvas, Paint base, Shader? shader, double opacity) {
    final paint = Paint.from(base)
      ..color = base.color.withValues(
        alpha: (base.color.a * opacity).clamp(0.0, 1.0),
      )
      ..shader = shader ?? base.shader;
    if (fill != null) {
      canvas.drawPath(fill!, paint);
      return;
    }
    if (strokes.isEmpty) return;
    canvas.save();
    if (clip != null) canvas.clipPath(clip!);
    for (final stroke in strokes) {
      canvas.save();
      if (stroke.clip != null) canvas.clipPath(stroke.clip!);
      final strokePaint = Paint.from(paint)
        ..style = stroke.paint.style
        ..strokeWidth = stroke.paint.strokeWidth
        ..strokeJoin = stroke.paint.strokeJoin
        ..strokeCap = stroke.paint.strokeCap;
      for (final path in stroke.paths) {
        canvas.drawPath(path, strokePaint);
      }
      for (final dot in stroke.dots) {
        if (stroke.roundDots) {
          canvas.drawCircle(dot, stroke.radius, strokePaint);
        } else {
          canvas.drawRect(
            Rect.fromCircle(center: dot, radius: stroke.radius),
            strokePaint,
          );
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }
}

final class _BorderStrokeDrawing {
  const _BorderStrokeDrawing({
    required this.paint,
    required this.paths,
    required this.dots,
    required this.radius,
    required this.roundDots,
    this.clip,
  });
  final Paint paint;
  final Path? clip;
  final List<Path> paths;
  final List<Offset> dots;
  final double radius;
  final bool roundDots;
}

Path borderCanvasPath(BorderVectorPath vector, {bool evenOdd = true}) {
  final path = Path()
    ..fillType = evenOdd ? PathFillType.evenOdd : PathFillType.nonZero;
  for (final command in vector.commands) {
    switch (command) {
      case BorderMove(:final point):
        path.moveTo(point.x, point.y);
      case BorderLine(:final point):
        path.lineTo(point.x, point.y);
      case BorderQuadratic(:final control, :final point):
        path.quadraticBezierTo(control.x, control.y, point.x, point.y);
      case BorderCubic(:final first, :final second, :final point):
        path.cubicTo(first.x, first.y, second.x, second.y, point.x, point.y);
      case BorderArc(:final center, :final radius, :final start, :final sweep):
        path.arcTo(
          Rect.fromCenter(
            center: Offset(center.x, center.y),
            width: radius.x * 2,
            height: radius.y * 2,
          ),
          start,
          sweep,
          false,
        );
      case BorderClose():
        path.close();
    }
  }
  return path;
}
