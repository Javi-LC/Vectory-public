import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../application/snapping/snap_engine.dart';
import '../application/transform_handle.dart';
import '../core/model/vectory_document.dart';
import '../rendering/document_canvas_renderer.dart';
import '../rendering/document_glass_renderer.dart';
import '../rendering/document_image_cache.dart';
import 'snap_guide_overlay.dart';
import 'selection_geometry.dart';
import 'viewport_geometry.dart';
import 'editor_tool.dart';

final class DocumentPainter extends CustomPainter {
  const DocumentPainter({
    required this.document,
    required this.geometry,
    this.glassRenderer,
    this.imageCache,
    this.imageRevision = 0,
    this.devicePixelRatio = 1,
    this.gridColor = const Color(0xff1e1e22),
  });

  final VectoryDocument document;
  final ViewportGeometry geometry;
  final Color gridColor;
  final DocumentGlassRenderer? glassRenderer;
  final DocumentImageCache? imageCache;
  final int imageRevision;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final artboard = document.activeArtboard;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final step = (35 * geometry.scale).clamp(18.0, 100.0);
    for (var x = geometry.offset.dx % step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = geometry.offset.dy % step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.save();
    canvas.translate(geometry.offset.dx, geometry.offset.dy);
    canvas.scale(geometry.scale);

    final artboardRect = Rect.fromLTWH(
      0,
      0,
      artboard.size.width,
      artboard.size.height,
    );
    final artboardPath = Path()..addRect(artboardRect);
    canvas.drawShadow(
      artboardPath,
      const Color(0xaa000000),
      24 / geometry.scale,
      false,
    );
    paintArtboardContent(
      canvas,
      artboard,
      glassRenderer: glassRenderer,
      imageCache: imageCache,
      demand: geometry.scale * devicePixelRatio,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(DocumentPainter oldDelegate) =>
      oldDelegate.devicePixelRatio != devicePixelRatio ||
      oldDelegate.document != document ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.geometry != geometry ||
      oldDelegate.imageRevision != imageRevision;
}

/// Editor chrome painted above the document. Exports use only artboard content.
final class SelectionOverlayPainter extends CustomPainter {
  const SelectionOverlayPainter({
    required this.artboard,
    required this.geometry,
    required this.selectedNodeId,
    this.selectedNodeIds = const {},
    this.hoveredRadiusHandle,
    this.activeHandle,
    this.activeCorner,
    this.mode = EditorCanvasMode.move,
    required this.snapGuides,
    required this.selectionColor,
  });

  final Artboard artboard;
  final ViewportGeometry geometry;
  final String? selectedNodeId;
  final Set<String> selectedNodeIds;
  final TransformHandle? hoveredRadiusHandle;
  final TransformHandle? activeHandle;
  final NodeCorner? activeCorner;
  final EditorCanvasMode mode;
  final List<SnapGuide> snapGuides;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(geometry.offset.dx, geometry.offset.dy);
    canvas.scale(geometry.scale);
    final selectedIds = {...selectedNodeIds, ?selectedNodeId};
    for (final id in selectedIds) {
      final selected = artboard.nodeById(id);
      if (selected != null && artboard.layerStateOf(id)?.visible == true) {
        _paintSelection(
          canvas,
          selected,
          size,
          editable:
              id == selectedNodeId &&
              artboard.layerStateOf(id)?.locked == false,
        );
      }
    }
    paintSnapGuides(canvas, snapGuides, geometry.scale, selectionColor);
    canvas.restore();
  }

  void _paintSelection(
    Canvas canvas,
    DocumentNode node,
    Size viewport, {
    required bool editable,
  }) {
    final inverseScale = 1 / geometry.scale;
    final center = node.center;
    canvas.save();
    canvas.translate(center.x, center.y);
    canvas.rotate(node.rotationRadians);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: node.size.width,
      height: node.size.height,
    );
    final outline = Paint()
      ..color = selectionColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * inverseScale;
    canvas.drawRect(rect, outline);
    if (editable && node is! GroupNode) {
      final horizontal = (rect.width / 4).clamp(0.0, 17 * inverseScale);
      final vertical = (rect.height / 4).clamp(0.0, 17 * inverseScale);
      final cornerPaint = Paint()
        ..color = selectionColor
        ..strokeWidth = 2.6 * inverseScale
        ..strokeCap = StrokeCap.round;
      for (final (corner, x, y) in [
        (rect.topLeft, horizontal, vertical),
        (rect.topRight, -horizontal, vertical),
        (rect.bottomRight, -horizontal, -vertical),
        (rect.bottomLeft, horizontal, -vertical),
      ]) {
        canvas.drawLine(corner, corner + Offset(x, 0), cornerPaint);
        canvas.drawLine(corner, corner + Offset(0, y), cornerPaint);
      }
    }
    canvas.restore();
    if (node is GroupNode || !editable) return;

    if (mode == EditorCanvasMode.move || mode == EditorCanvasMode.size) {
      final rotateStart = node.localToWorld(Vec2(0, -node.size.height / 2));
      final rotateEnd = node.localToWorld(
        Vec2(0, -node.size.height / 2 - 28 * inverseScale),
      );
      canvas.drawLine(
        Offset(rotateStart.x, rotateStart.y),
        Offset(rotateEnd.x, rotateEnd.y),
        outline,
      );
    }

    final handlePaint = Paint()..color = const Color(0xfff7f8fc);
    final handleBorder = Paint()
      ..color = selectionColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * inverseScale;
    final shadow = Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.8 * inverseScale);
    final shadowOffset = Offset(0, 1.2 * inverseScale);
    Offset? activeCenter;
    for (final point in selectionHandles(node, geometry.scale, mode: mode)) {
      final center = Offset(point.position.x, point.position.y);
      if (point.handle == activeHandle) activeCenter = center;
      if (point.handle.isRadius) {
        final active = point.handle == activeHandle;
        final selected = point.handle.corner == activeCorner;
        final hovered =
            activeHandle == null && point.handle == hoveredRadiusHandle;
        final radius =
            (active
                ? 6.5
                : hovered
                ? 5.75
                : 5.0) *
            inverseScale;
        canvas.drawCircle(center + shadowOffset, radius, shadow);
        if (active || hovered) {
          canvas.drawCircle(
            center,
            radius + (active ? 4 : 3) * inverseScale,
            Paint()
              ..color = selectionColor.withValues(alpha: active ? .45 : .15),
          );
        }
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = hovered || selected
                ? Color.lerp(Colors.white, selectionColor, .12)!
                : Colors.white,
        );
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = selectionColor
            ..style = PaintingStyle.stroke
            ..strokeWidth =
                (active
                    ? 2.8
                    : selected
                    ? 2.3
                    : 1.6) *
                inverseScale,
        );
      } else if (point.handle == TransformHandle.rotate) {
        final radius = 7.5 * inverseScale;
        canvas.drawCircle(center + shadowOffset, radius, shadow);
        canvas.drawCircle(center, radius, handlePaint);
        canvas.drawCircle(center, radius, handleBorder);
      } else {
        final square = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: 10 * inverseScale,
            height: 10 * inverseScale,
          ),
          Radius.circular(2 * inverseScale),
        );
        canvas.drawRRect(square.shift(shadowOffset), shadow);
        canvas.drawRRect(square, handlePaint);
        canvas.drawRRect(square, handleBorder);
      }
    }
    final labelText = switch (activeHandle) {
      final handle? when handle.isResize =>
        '${node.size.width.toStringAsFixed(1)} \u00d7 ${node.size.height.toStringAsFixed(1)}',
      TransformHandle.rotate =>
        '${(node.rotationRadians * 180 / math.pi).toStringAsFixed(1)}\u00b0',
      final handle? when handle.corner != null && node is RectangleNode =>
        'R ${node.cornerRadii.at(handle.corner!).toStringAsFixed(1)}',
      _ => null,
    };
    if (labelText != null && activeCenter != null) {
      final text = TextPainter(
        text: TextSpan(
          text: labelText,
          style: TextStyle(
            color: Colors.white,
            fontFamily: 'Inter',
            fontSize: 11 * inverseScale,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = text.width + 12 * inverseScale;
      final height = text.height + 6 * inverseScale;
      final minimum = (const Offset(4, 4) - geometry.offset) * inverseScale;
      final maximum =
          (viewport.bottomRight(const Offset(-4, -4)) - geometry.offset) *
          inverseScale;
      final label = Rect.fromLTWH(
        (activeCenter.dx + 12 * inverseScale).clamp(
          minimum.dx,
          math.max(minimum.dx, maximum.dx - width),
        ),
        (activeCenter.dy + 12 * inverseScale).clamp(
          minimum.dy,
          math.max(minimum.dy, maximum.dy - height),
        ),
        width,
        height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(label, Radius.circular(4 * inverseScale)),
        Paint()..color = const Color(0xff19191c),
      );
      text.paint(canvas, label.topLeft + Offset(6, 3) * inverseScale);
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(SelectionOverlayPainter oldDelegate) =>
      oldDelegate.artboard != artboard ||
      oldDelegate.geometry != geometry ||
      oldDelegate.selectedNodeId != selectedNodeId ||
      oldDelegate.hoveredRadiusHandle != hoveredRadiusHandle ||
      oldDelegate.activeHandle != activeHandle ||
      oldDelegate.activeCorner != activeCorner ||
      oldDelegate.mode != mode ||
      !setEquals(oldDelegate.selectedNodeIds, selectedNodeIds) ||
      oldDelegate.snapGuides != snapGuides ||
      oldDelegate.selectionColor != selectionColor;
}
