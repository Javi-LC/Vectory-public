import 'dart:math' as math;

import '../application/transform_handle.dart';
import '../core/model/vectory_document.dart';
import 'editor_tool.dart';

/// Shared geometry for painting and hit-testing selection handles. Distances
/// expressed in screen pixels stay usable at every viewport zoom.
final class SelectionHandlePoint {
  const SelectionHandlePoint(this.handle, this.position);

  final TransformHandle handle;
  final Vec2 position;
}

List<SelectionHandlePoint> selectionHandles(
  DocumentNode node,
  double zoom, {
  EditorCanvasMode mode = EditorCanvasMode.move,
}) {
  if (node is GroupNode) return const [];
  final halfWidth = node.size.width / 2;
  final halfHeight = node.size.height / 2;
  final compact = math.min(node.size.width, node.size.height) * zoom < 68;
  final result = <SelectionHandlePoint>[
    if (mode == EditorCanvasMode.move || mode == EditorCanvasMode.size) ...[
      SelectionHandlePoint(
        TransformHandle.rotate,
        node.localToWorld(Vec2(0, -halfHeight - 28 / zoom)),
      ),
      for (final entry in <(TransformHandle, Vec2)>[
        (TransformHandle.topLeft, Vec2(-halfWidth, -halfHeight)),
        if (!compact) (TransformHandle.top, Vec2(0, -halfHeight)),
        (TransformHandle.topRight, Vec2(halfWidth, -halfHeight)),
        if (!compact) (TransformHandle.right, Vec2(halfWidth, 0)),
        (TransformHandle.bottomRight, Vec2(halfWidth, halfHeight)),
        if (!compact) (TransformHandle.bottom, Vec2(0, halfHeight)),
        (TransformHandle.bottomLeft, Vec2(-halfWidth, halfHeight)),
        if (!compact) (TransformHandle.left, Vec2(-halfWidth, 0)),
      ])
        SelectionHandlePoint(entry.$1, node.localToWorld(entry.$2)),
    ],
  ];
  final minimumRadiusSize = mode == EditorCanvasMode.vector ? 48 : 84;
  if (node case RectangleNode(:final cornerRadii)
      when (mode == EditorCanvasMode.move || mode == EditorCanvasMode.vector) &&
          node.size.width * zoom >= minimumRadiusSize &&
          node.size.height * zoom >= minimumRadiusSize) {
    for (final entry in <(TransformHandle, NodeCorner)>[
      (TransformHandle.radiusTopLeft, NodeCorner.topLeft),
      (TransformHandle.radiusTopRight, NodeCorner.topRight),
      (TransformHandle.radiusBottomRight, NodeCorner.bottomRight),
      (TransformHandle.radiusBottomLeft, NodeCorner.bottomLeft),
    ]) {
      final corner = entry.$2;
      final inset = math.min(
        15 / zoom + cornerRadii.at(corner),
        math.min(halfWidth, halfHeight) - 12 / zoom,
      );
      final signX =
          corner == NodeCorner.topLeft || corner == NodeCorner.bottomLeft
          ? -1.0
          : 1.0;
      final signY =
          corner == NodeCorner.topLeft || corner == NodeCorner.topRight
          ? -1.0
          : 1.0;
      result.add(
        SelectionHandlePoint(
          entry.$1,
          node.localToWorld(
            Vec2(signX * (halfWidth - inset), signY * (halfHeight - inset)),
          ),
        ),
      );
    }
  }
  return result;
}

TransformHandle? hitTestSelectionHandle(
  DocumentNode? node,
  Vec2 documentPoint,
  double zoom, {
  EditorCanvasMode mode = EditorCanvasMode.move,
  bool touch = false,
}) {
  if (node == null || node is GroupNode) return null;
  TransformHandle? closest;
  var bestDistanceSquared = double.infinity;
  final shortSidePx = math.min(node.size.width, node.size.height) * zoom;
  for (final point in selectionHandles(node, zoom, mode: mode)) {
    final dx = (point.position.x - documentPoint.x) * zoom;
    final dy = (point.position.y - documentPoint.y) * zoom;
    final distanceSquared = dx * dx + dy * dy;
    final hitRadius = touch
        ? math.min(19.0, math.max(12.0, shortSidePx / 4))
        : 11.0;
    if (distanceSquared <= hitRadius * hitRadius &&
        distanceSquared < bestDistanceSquared) {
      closest = point.handle;
      bestDistanceSquared = distanceSquared;
    }
  }
  return closest;
}
