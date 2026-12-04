import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/model/vectory_document.dart';
import 'viewport_geometry.dart';

/// Session state, never document state. Panels overlay this coordinate space;
/// layout changes must not refit or recenter a camera the user has positioned.
final class EditorCamera extends ChangeNotifier {
  ViewportGeometry? _geometry;
  ViewportGeometry get geometry =>
      _geometry ?? const ViewportGeometry(scale: 1, offset: Offset.zero);
  bool get initialized => _geometry != null;

  void initialize(Rect visibleArea, Size2 artboard) {
    if (initialized) return;
    final fit = ViewportGeometry.fit(
      viewportSize: visibleArea.size,
      artboardSize: artboard,
      padding: 48,
    );
    _geometry = ViewportGeometry(
      scale: fit.scale,
      offset: fit.offset + visibleArea.topLeft,
    );
  }

  void fit(Rect visibleArea, Size2 artboard) {
    _geometry = null;
    initialize(visibleArea, artboard);
    notifyListeners();
  }

  void pan(Offset delta) {
    if (!initialized || delta == Offset.zero) return;
    _geometry = ViewportGeometry(
      scale: geometry.scale,
      offset: geometry.offset + delta,
    );
    notifyListeners();
  }

  void zoomTo(double scale, Offset anchor) {
    if (!initialized || !scale.isFinite) return;
    scale = scale.clamp(.05, 8);
    final before = geometry;
    if (before.scale == scale) return;
    final ratio = scale / before.scale;
    _geometry = ViewportGeometry(
      scale: scale,
      offset: anchor - (anchor - before.offset) * ratio,
    );
    notifyListeners();
  }

  void zoomByWheel(double delta, Offset anchor) =>
      zoomTo(geometry.scale * math.exp(-delta * .0015), anchor);
}
