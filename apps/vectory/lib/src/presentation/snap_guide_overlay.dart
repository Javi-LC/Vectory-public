import 'package:flutter/material.dart';

import '../application/snapping/snap_engine.dart';

/// Paints transient editor feedback in document coordinates. Neither this
/// overlay nor the current selection is part of the saved/exported document.
void paintSnapGuides(
  Canvas canvas,
  List<SnapGuide> guides,
  double zoom,
  Color accent,
) {
  if (guides.isEmpty) return;
  final pixel = 1 / zoom;
  final line = Paint()
    ..color = accent.withValues(alpha: .9)
    ..strokeWidth = pixel
    ..isAntiAlias = true;

  for (final guide in guides) {
    final start = Offset(guide.from.$1, guide.from.$2);
    final end = Offset(guide.to.$1, guide.to.$2);
    canvas.drawLine(start, end, line);

    if (guide.kind == SnapGuideKind.diagonal ||
        guide.kind == SnapGuideKind.diagonalSpacing ||
        guide.kind == SnapGuideKind.rotation ||
        guide.kind == SnapGuideKind.radius ||
        guide.kind == SnapGuideKind.concentric) {
      canvas.drawCircle(start, 2.5 * pixel, line);
      if (guide.kind == SnapGuideKind.concentric) {
        canvas.drawCircle(
          end,
          5 * pixel,
          Paint()
            ..color = accent
            ..strokeWidth = 1.5 * pixel
            ..style = PaintingStyle.stroke,
        );
      } else {
        canvas.drawCircle(end, 2.5 * pixel, line);
      }
      if (guide.kind == SnapGuideKind.diagonalSpacing) {
        canvas.drawCircle((start + end) / 2, 2.5 * pixel, line);
      }
    } else if (guide.kind != SnapGuideKind.alignment) {
      final vector = end - start;
      if (vector.distance > 0) {
        final normal =
            Offset(-vector.dy, vector.dx) * (4 * pixel / vector.distance);
        canvas.drawLine(start - normal, start + normal, line);
        canvas.drawLine(end - normal, end + normal, line);
        if (guide.kind == SnapGuideKind.midpoint) {
          final middle = (start + end) / 2;
          canvas.drawLine(middle - normal, middle + normal, line);
        }
      }
    }

    final label = guide.label;
    if (label == null) continue;
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: accent,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final midpoint = guide.kind == SnapGuideKind.rotation
        ? end
        : (start + end) / 2;
    canvas.save();
    canvas.translate(midpoint.dx, midpoint.dy);
    canvas.scale(pixel);
    final origin = switch (guide.axis) {
      SnapAxis.x => Offset(-text.width / 2, -text.height - 7),
      SnapAxis.y => Offset(7, -text.height / 2),
      SnapAxis.diagonal => Offset(7, -text.height - 7),
    };
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          origin.dx - 4,
          origin.dy - 2,
          text.width + 8,
          text.height + 4,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xff171719),
    );
    text.paint(canvas, origin);
    canvas.restore();
    text.dispose();
  }
}
