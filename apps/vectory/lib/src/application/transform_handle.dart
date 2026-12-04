import '../core/model/vectory_document.dart';
import 'snapping/snap_engine.dart';

/// One semantic gesture target, independent of its visual hit area.
enum TransformHandle {
  move,
  rotate,
  topLeft,
  top,
  topRight,
  right,
  bottomRight,
  bottom,
  bottomLeft,
  left,
  radiusTopLeft,
  radiusTopRight,
  radiusBottomRight,
  radiusBottomLeft;

  bool get isResize => index >= topLeft.index && index <= left.index;
  bool get isRadius =>
      index >= radiusTopLeft.index && index <= radiusBottomLeft.index;

  SnapResizeEdges get resizeEdges => SnapResizeEdges(
    left: this == topLeft || this == left || this == bottomLeft,
    top: this == topLeft || this == top || this == topRight,
    right: this == topRight || this == right || this == bottomRight,
    bottom: this == bottomLeft || this == bottom || this == bottomRight,
  );

  NodeCorner? get corner => switch (this) {
    radiusTopLeft => NodeCorner.topLeft,
    radiusTopRight => NodeCorner.topRight,
    radiusBottomRight => NodeCorner.bottomRight,
    radiusBottomLeft => NodeCorner.bottomLeft,
    _ => null,
  };
}
