import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/model/vectory_document.dart';
import 'document_image_cache.dart';

Gradient flutterFillGradient(FillGradient fill) {
  final colors = [for (final stop in fill.stops) Color(stop.color.value)];
  final stops = [for (final stop in fill.stops) stop.position];
  final center = Alignment(fill.center.x * 2 - 1, fill.center.y * 2 - 1);
  return switch (fill.kind) {
    GradientKind.linear => LinearGradient(
      begin: Alignment(-math.cos(fill.angle), -math.sin(fill.angle)),
      end: Alignment(math.cos(fill.angle), math.sin(fill.angle)),
      colors: colors,
      stops: stops,
    ),
    GradientKind.radial => RadialGradient(
      center: center,
      radius: fill.radius,
      colors: colors,
      stops: stops,
    ),
    GradientKind.angular => SweepGradient(
      center: center,
      colors: colors,
      stops: stops,
      transform: _CenteredRotation(fill.angle, fill.center),
    ),
  };
}

Paint nodeFillPaint(
  DocumentNode node,
  ArgbColor color,
  Rect bounds, {
  DocumentImageCache? imageCache,
}) {
  final gradient = gradientOf(node);
  final layers = textureLayersOf(node);
  final texture = layers.isNotEmpty ? layers.first.texture : textureOf(node);
  final image = texture == null ? null : imageCache?.imageFor(texture);
  final shader = image != null && !bounds.isEmpty
      ? imageTextureShader(image, bounds)
      : gradient == null || bounds.isEmpty
      ? null
      : flutterFillGradient(gradient).createShader(bounds);
  return Paint()
    ..color = gradient == null && texture == null
        ? Color(color.value)
        : Color((color.value & 0xff000000) | 0xffffff)
    ..shader = shader;
}

List<Paint> nodeFillPaints(
  DocumentNode node,
  ArgbColor color,
  Rect bounds, {
  DocumentImageCache? imageCache,
}) {
  final layers = textureLayersOf(node);
  final explicit = switch (node) {
    RectangleNode() => node.textureLayers,
    ShapeNode() => node.textureLayers,
    TextNode() => node.textureLayers,
    _ => const <ImageTextureLayer>[],
  };
  // Preserve the exact alpha behavior of v9's single texture property.
  if (explicit.isEmpty) {
    return [nodeFillPaint(node, color, bounds, imageCache: imageCache)];
  }
  final includeBase = switch (node) {
    RectangleNode() => node.includeBaseColor,
    ShapeNode() => node.includeBaseColor,
    TextNode() => node.includeBaseColor,
    _ => false,
  };
  final paints = <Paint>[];
  if (includeBase) {
    final gradient = gradientOf(node);
    paints.add(
      Paint()
        ..color = Color(0xff000000 | (color.value & 0x00ffffff))
        ..shader = gradient == null || bounds.isEmpty
            ? null
            : flutterFillGradient(gradient).createShader(bounds),
    );
  }
  for (final layer in layers) {
    final image = imageCache?.imageFor(layer.texture);
    if (image == null || bounds.isEmpty) continue;
    paints.add(
      Paint()
        ..color = Colors.white.withValues(alpha: layer.opacity)
        ..shader = imageTextureLayerShader(
          image,
          bounds,
          layer,
          sourceSize: imageCache?.sourceSizeFor(layer.texture),
        ),
    );
  }
  return paints;
}

void paintNodeFillLayers(
  Canvas canvas,
  DocumentNode node,
  ArgbColor color,
  Rect bounds,
  void Function(Paint paint) draw, {
  DocumentImageCache? imageCache,
}) {
  final paints = nodeFillPaints(node, color, bounds, imageCache: imageCache);
  final layers = switch (node) {
    RectangleNode() => node.textureLayers,
    ShapeNode() => node.textureLayers,
    TextNode() => node.textureLayers,
    _ => const <ImageTextureLayer>[],
  };
  if (layers.isEmpty) {
    for (final paint in paints) {
      draw(paint);
    }
    return;
  }
  final opacity = Color(color.value).a;
  if (opacity == 0 || paints.isEmpty) return;
  if (opacity == 1 || paints.length == 1) {
    for (final paint in paints) {
      paint.color = paint.color.withValues(alpha: paint.color.a * opacity);
      draw(paint);
    }
    return;
  }
  canvas.saveLayer(
    bounds,
    Paint()..color = Colors.white.withValues(alpha: opacity),
  );
  for (final paint in paints) {
    draw(paint);
  }
  canvas.restore();
}

ui.ImageShader imageTextureLayerShader(
  ui.Image image,
  Rect bounds,
  ImageTextureLayer layer, {
  Size2? sourceSize,
}) {
  if (layer.mode == TextureFillMode.stretch) {
    return imageTextureShader(image, bounds);
  }
  final sourceWidth = sourceSize?.width ?? image.width.toDouble();
  final sourceHeight = sourceSize?.height ?? image.height.toDouble();
  final scale = layer.scaleMode == TextureScaleMode.fit
      ? math.min(bounds.width / sourceWidth, bounds.height / sourceHeight)
      : layer.scale;
  final renderedScaleX = sourceWidth * scale / image.width;
  final renderedScaleY = sourceHeight * scale / image.height;
  final tileW = sourceWidth * scale;
  final tileH = sourceHeight * scale;
  final left = bounds.left + (bounds.width - tileW) / 2;
  final top = bounds.top + (bounds.height - tileH) / 2;
  final transform = Float64List.fromList([
    renderedScaleX,
    0,
    0,
    0,
    0,
    renderedScaleY,
    0,
    0,
    0,
    0,
    1,
    0,
    left,
    top,
    0,
    1,
  ]);
  return ui.ImageShader(
    image,
    ui.TileMode.repeated,
    ui.TileMode.repeated,
    transform,
  );
}

ui.ImageShader imageTextureShader(ui.Image image, Rect bounds) {
  final transform = Float64List.fromList([
    bounds.width / image.width,
    0,
    0,
    0,
    0,
    bounds.height / image.height,
    0,
    0,
    0,
    0,
    1,
    0,
    bounds.left,
    bounds.top,
    0,
    1,
  ]);
  return ui.ImageShader(image, ui.TileMode.clamp, ui.TileMode.clamp, transform);
}

/// Rotate around the gradient's own center, including off-center angular fills.
final class _CenteredRotation extends GradientTransform {
  const _CenteredRotation(this.angle, this.center);
  final double angle;
  final Vec2 center;
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final x = bounds.left + center.x * bounds.width;
    final y = bounds.top + center.y * bounds.height;
    final cosine = math.cos(angle), sine = math.sin(angle);
    return Matrix4.rotationZ(angle)..setTranslationRaw(
      x * (1 - cosine) + y * sine,
      y * (1 - cosine) - x * sine,
      0,
    );
  }
}
