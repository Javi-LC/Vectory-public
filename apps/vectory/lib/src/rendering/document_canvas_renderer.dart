import 'package:flutter/material.dart';

import '../core/model/vectory_document.dart';
import 'fill_gradient.dart';
import 'document_glass_renderer.dart';
import 'node_border.dart';
import 'text_block.dart';
import 'document_image_cache.dart';

void paintArtboardContent(
  Canvas canvas,
  Artboard artboard, {
  DocumentGlassRenderer? glassRenderer,
  double demand = 1,
  DocumentImageCache? imageCache,
}) {
  if (artboardHasGlass(artboard)) {
    if (glassRenderer == null) {
      throw StateError('A document with glass requires a session renderer');
    }
    glassRenderer.paint(
      canvas,
      artboard,
      demand: demand,
      imageCache: imageCache,
    );
    return;
  }
  // Hiding/removing the final material releases session GPU derivatives too.
  glassRenderer?.dispose();
  final bounds = Rect.fromLTWH(0, 0, artboard.size.width, artboard.size.height);
  canvas.drawRect(bounds, Paint()..color = Color(artboard.background.value));
  canvas.save();
  canvas.clipRect(bounds);
  for (final node in artboard.nodes) {
    paintDocumentNode(canvas, node, imageCache: imageCache);
  }
  canvas.restore();
}

void paintDocumentNode(
  Canvas canvas,
  DocumentNode node, {
  DocumentImageCache? imageCache,
}) {
  if (!node.visible) return;
  switch (node) {
    case ShapeNode():
      canvas.save();
      _rotateCanvasForNode(canvas, node);
      final rect = Rect.fromLTWH(
        node.position.x,
        node.position.y,
        node.size.width,
        node.size.height,
      );
      if (node.kind == ShapeKind.ellipse) {
        paintNodeFillLayers(
          canvas,
          node,
          node.fill,
          rect,
          (paint) => canvas.drawOval(rect, paint),
          imageCache: imageCache,
        );
      } else {
        final path = Path();
        final points = node.vertices;
        path.moveTo(
          rect.left + points.first.x * rect.width,
          rect.top + points.first.y * rect.height,
        );
        for (final point in points.skip(1)) {
          path.lineTo(
            rect.left + point.x * rect.width,
            rect.top + point.y * rect.height,
          );
        }
        path.close();
        paintNodeFillLayers(
          canvas,
          node,
          node.fill,
          rect,
          (paint) => canvas.drawPath(path, paint),
          imageCache: imageCache,
        );
      }
      paintNodeBorder(canvas, node, imageCache: imageCache);
      canvas.restore();
    case RectangleNode():
      canvas.save();
      _rotateCanvasForNode(canvas, node);
      final rect = Rect.fromLTWH(
        node.position.x,
        node.position.y,
        node.size.width,
        node.size.height,
      );
      final radii = node.cornerRadii.clampedTo(node.size);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(radii.topLeft),
        topRight: Radius.circular(radii.topRight),
        bottomRight: Radius.circular(radii.bottomRight),
        bottomLeft: Radius.circular(radii.bottomLeft),
      );
      paintNodeFillLayers(
        canvas,
        node,
        node.fill,
        rect,
        (paint) => canvas.drawRRect(rrect, paint),
        imageCache: imageCache,
      );
      paintNodeBorder(canvas, node, imageCache: imageCache);
      canvas.restore();
    case TextNode():
      canvas.save();
      _rotateCanvasForNode(canvas, node);
      final outline = nodeTextOutlinePath(node);
      if (node.format != null) {
        final bounds = Rect.fromLTWH(
          node.position.x,
          node.position.y,
          node.size.width,
          node.size.height,
        );
        paintNodeFillLayers(
          canvas,
          node,
          node.color,
          bounds,
          (paint) => paintFormattedText(canvas, node, bounds, paint),
          imageCache: imageCache,
        );
      } else if (outline != null) {
        final rect = Rect.fromLTWH(
          node.position.x,
          node.position.y,
          node.size.width,
          node.size.height,
        );
        paintNodeFillLayers(
          canvas,
          node,
          node.color,
          rect,
          (paint) => canvas.drawPath(outline, paint),
          imageCache: imageCache,
        );
      } else {
        paintNodeFillLayers(
          canvas,
          node,
          node.color,
          Rect.fromLTWH(
            node.position.x,
            node.position.y,
            node.size.width,
            node.size.height,
          ),
          (fillPaint) {
            final painter = TextPainter(
              text: TextSpan(
                text: node.text,
                style: TextStyle(
                  foreground: fillPaint,
                  fontFamily: 'VectoryText',
                  fontSize: node.fontSize,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout(maxWidth: node.size.width);
            painter.paint(canvas, Offset(node.position.x, node.position.y));
            painter.dispose();
          },
          imageCache: imageCache,
        );
      }
      paintNodeBorder(canvas, node, imageCache: imageCache);
      canvas.restore();
    case ImageNode():
      final image = imageCache?.imageFor(node.image);
      if (image == null) return;
      canvas.save();
      _rotateCanvasForNode(canvas, node);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(
          node.position.x,
          node.position.y,
          node.size.width,
          node.size.height,
        ),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, node.opacity),
      );
      canvas.restore();
    case GroupNode():
      for (final child in node.children) {
        paintDocumentNode(canvas, child, imageCache: imageCache);
      }
  }
}

void _rotateCanvasForNode(Canvas canvas, DocumentNode node) {
  if (node.rotationRadians == 0) return;
  final center = node.center;
  canvas.translate(center.x, center.y);
  canvas.rotate(node.rotationRadians);
  canvas.translate(-center.x, -center.y);
}
