import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/model/vectory_document.dart';

final class ViewportGeometry {
  const ViewportGeometry({required this.scale, required this.offset});

  factory ViewportGeometry.fit({
    required Size viewportSize,
    required Size2 artboardSize,
    double padding = 32,
  }) {
    final availableWidth = math.max(1, viewportSize.width - padding * 2);
    final availableHeight = math.max(1, viewportSize.height - padding * 2);
    final scale = math.min(
      availableWidth / artboardSize.width,
      availableHeight / artboardSize.height,
    );
    final renderedWidth = artboardSize.width * scale;
    final renderedHeight = artboardSize.height * scale;
    return ViewportGeometry(
      scale: scale,
      offset: Offset(
        (viewportSize.width - renderedWidth) / 2,
        (viewportSize.height - renderedHeight) / 2,
      ),
    );
  }

  final double scale;
  final Offset offset;

  Vec2 toDocument(Offset localPosition) {
    return Vec2(
      (localPosition.dx - offset.dx) / scale,
      (localPosition.dy - offset.dy) / scale,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ViewportGeometry &&
      other.scale == scale &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(scale, offset);
}
