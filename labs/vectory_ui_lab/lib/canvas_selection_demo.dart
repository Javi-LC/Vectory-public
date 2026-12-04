import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design/ui_lab_design.dart';
import 'snapping/snap_engine.dart';

/// A self-contained interaction prototype, not the document's shape model.
/// The same selection chrome can later be driven by real document geometry.
class CanvasSelectionDemo extends StatefulWidget {
  const CanvasSelectionDemo({super.key, this.supportsCornerRadius = true});

  final bool supportsCornerRadius;

  @override
  State<CanvasSelectionDemo> createState() => _CanvasSelectionDemoState();
}

enum _Edge { left, top, right, bottom }

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

/// Provisional lab binding; the editor can replace it without touching the
/// engine or drag code when its final keyboard shortcuts are defined.
final class SnappingInputPolicy {
  SnappingInputPolicy({Set<LogicalKeyboardKey>? temporaryBypassKeys})
    : temporaryBypassKeys =
          temporaryBypassKeys ??
          {LogicalKeyboardKey.altLeft, LogicalKeyboardKey.altRight};

  final Set<LogicalKeyboardKey> temporaryBypassKeys;

  bool isBypassed(Set<LogicalKeyboardKey> pressed) =>
      pressed.any(temporaryBypassKeys.contains);
}

class _CanvasSelectionDemoState extends State<CanvasSelectionDemo> {
  static const _margin = 42.0;
  static const _minimumWidth = 64.0;
  static const _minimumHeight = 48.0;
  static const _snapEngine = SnapEngine();
  static final _inputPolicy = SnappingInputPolicy();

  Size? _viewport;
  Offset? _center;
  double _width = 226;
  double _height = 146;
  double _angle = 0;
  bool _selected = true;
  final Map<_Corner, double> _radii = {
    for (final corner in _Corner.values) corner: 22,
  };
  double _rotationStart = 0;
  double _pointerStart = 0;
  Offset? _lastPointer;
  SnapSession? _snapSession;
  List<SnapGuide> _guides = const [];
  Offset? _rawCenter;
  double? _rawWidth;
  double? _rawHeight;
  double? _rawRadius;

  List<SnapTarget> _demoTargets(Size viewport) => [
    SnapTarget(
      id: 'reference-left',
      bounds: SnapRect(
        viewport.width * .11,
        viewport.height * .20,
        math.min(88, viewport.width * .18),
        58,
      ),
      cornerRadii: const SnapCornerRadii.all(8),
    ),
    SnapTarget(
      id: 'reference-right',
      bounds: SnapRect(
        viewport.width * .72,
        viewport.height * .21,
        math.min(82, viewport.width * .17),
        64,
      ),
      cornerRadii: const SnapCornerRadii.all(8),
    ),
    SnapTarget(
      id: 'reference-bottom',
      bounds: SnapRect(
        viewport.width * .65,
        viewport.height * .62,
        math.min(74, viewport.width * .17),
        52,
      ),
      cornerRadii: const SnapCornerRadii.all(8),
    ),
  ];

  SnapRect _worldBounds(Offset center, double width, double height) {
    final c = math.cos(_angle).abs();
    final s = math.sin(_angle).abs();
    final boundWidth = width * c + height * s;
    final boundHeight = width * s + height * c;
    return SnapRect(
      center.dx - boundWidth / 2,
      center.dy - boundHeight / 2,
      boundWidth,
      boundHeight,
    );
  }

  void _beginSnap() {
    final viewport = _viewport;
    if (viewport == null) return;
    _rawCenter = _center;
    _rawWidth = _width;
    _rawHeight = _height;
    _rawRadius = null;
    _snapSession = _snapEngine.begin(
      canvas: SnapRect(0, 0, viewport.width, viewport.height),
      targets: _demoTargets(viewport),
      selectedIds: const {'demo-main'},
      zoom: 1,
    );
  }

  void _endSnap() {
    _snapSession?.clear();
    _snapSession = null;
    _rawCenter = null;
    _rawWidth = null;
    _rawHeight = null;
    _rawRadius = null;
    if (_guides.isNotEmpty) setState(() => _guides = const []);
  }

  bool get _bypassSnapping =>
      _inputPolicy.isBypassed(HardwareKeyboard.instance.logicalKeysPressed);

  void _move(Offset delta) {
    _rawCenter = (_rawCenter ?? _center!) + delta;
    final proposed = _worldBounds(_rawCenter!, _width, _height);
    final result = _snapSession?.move(proposed, bypass: _bypassSnapping);
    setState(() {
      _center =
          _rawCenter! +
          Offset(
            (result?.bounds.left ?? proposed.left) - proposed.left,
            (result?.bounds.top ?? proposed.top) - proposed.top,
          );
      _guides = result?.guides ?? const [];
    });
  }

  Offset _globalDelta(DragUpdateDetails details) {
    final delta =
        details.globalPosition - (_lastPointer ?? details.globalPosition);
    _lastPointer = details.globalPosition;
    return delta;
  }

  Offset _toLocalDelta(Offset delta) => Offset(
    delta.dx * math.cos(_angle) + delta.dy * math.sin(_angle),
    -delta.dx * math.sin(_angle) + delta.dy * math.cos(_angle),
  );

  Offset _toWorldDelta(Offset delta) => Offset(
    delta.dx * math.cos(_angle) - delta.dy * math.sin(_angle),
    delta.dx * math.sin(_angle) + delta.dy * math.cos(_angle),
  );

  void _resize(Set<_Edge> edges, Offset globalDelta) {
    final delta = _toLocalDelta(globalDelta);
    var shiftX = 0.0;
    var shiftY = 0.0;
    final rawWidth = _rawWidth ?? _width;
    final rawHeight = _rawHeight ?? _height;
    var nextWidth = rawWidth;
    var nextHeight = rawHeight;
    if (edges.contains(_Edge.left)) {
      nextWidth = (rawWidth - delta.dx).clamp(_minimumWidth, double.infinity);
      shiftX = (rawWidth - nextWidth) / 2;
    } else if (edges.contains(_Edge.right)) {
      nextWidth = (rawWidth + delta.dx).clamp(_minimumWidth, double.infinity);
      shiftX = (nextWidth - rawWidth) / 2;
    }
    if (edges.contains(_Edge.top)) {
      nextHeight = (rawHeight - delta.dy).clamp(
        _minimumHeight,
        double.infinity,
      );
      shiftY = (rawHeight - nextHeight) / 2;
    } else if (edges.contains(_Edge.bottom)) {
      nextHeight = (rawHeight + delta.dy).clamp(
        _minimumHeight,
        double.infinity,
      );
      shiftY = (nextHeight - rawHeight) / 2;
    }
    _rawCenter =
        (_rawCenter ?? _center!) + _toWorldDelta(Offset(shiftX, shiftY));
    _rawWidth = nextWidth;
    _rawHeight = nextHeight;
    final canSnapResize = _angle.abs() < .0001;
    final proposed = _worldBounds(_rawCenter!, nextWidth, nextHeight);
    final result = canSnapResize
        ? _snapSession?.resize(
            proposed,
            edges: SnapResizeEdges(
              left: edges.contains(_Edge.left),
              top: edges.contains(_Edge.top),
              right: edges.contains(_Edge.right),
              bottom: edges.contains(_Edge.bottom),
            ),
            bypass: _bypassSnapping,
          )
        : null;
    final sizeResult = canSnapResize
        ? null
        : _snapSession?.matchSize(
            nextWidth,
            nextHeight,
            sourceBounds: proposed,
            changeWidth:
                edges.contains(_Edge.left) || edges.contains(_Edge.right),
            changeHeight:
                edges.contains(_Edge.top) || edges.contains(_Edge.bottom),
            minWidth: _minimumWidth,
            minHeight: _minimumHeight,
            bypass: _bypassSnapping,
          );
    final snapped = result?.bounds ?? proposed;
    final width = sizeResult?.width ?? snapped.width;
    final height = sizeResult?.height ?? snapped.height;
    final localCorrection = Offset(
      edges.contains(_Edge.left)
          ? (nextWidth - width) / 2
          : edges.contains(_Edge.right)
          ? (width - nextWidth) / 2
          : 0,
      edges.contains(_Edge.top)
          ? (nextHeight - height) / 2
          : edges.contains(_Edge.bottom)
          ? (height - nextHeight) / 2
          : 0,
    );
    final snappedCenter = sizeResult == null
        ? Offset(snapped.centerX, snapped.centerY)
        : _rawCenter! + _toWorldDelta(localCorrection);
    setState(() {
      _center = snappedCenter;
      _width = width;
      _height = height;
      _guides = sizeResult == null
          ? result?.guides ?? const []
          : [
              if (sizeResult.snappedWidth)
                _rotatedSizeGuide(
                  center: snappedCenter,
                  width: width,
                  height: height,
                  measureWidth: true,
                  label: sizeResult.widthLabel,
                ),
              if (sizeResult.snappedHeight)
                _rotatedSizeGuide(
                  center: snappedCenter,
                  width: width,
                  height: height,
                  measureWidth: false,
                  label: sizeResult.heightLabel,
                ),
            ];
    });
  }

  SnapGuide _rotatedSizeGuide({
    required Offset center,
    required double width,
    required double height,
    required bool measureWidth,
    required String label,
  }) {
    final first = measureWidth
        ? Offset(-width / 2, height / 2 + 16)
        : Offset(width / 2 + 16, -height / 2);
    final second = measureWidth
        ? Offset(width / 2, height / 2 + 16)
        : Offset(width / 2 + 16, height / 2);
    final start = center + _toWorldDelta(first);
    final end = center + _toWorldDelta(second);
    return SnapGuide(
      kind: SnapGuideKind.size,
      axis: SnapAxis.diagonal,
      from: (start.dx, start.dy),
      to: (end.dx, end.dy),
      label: label,
    );
  }

  void _changeRadius(_Corner corner, Offset globalDelta) {
    final delta = _toLocalDelta(globalDelta);
    final inwardX = switch (corner) {
      _Corner.topLeft || _Corner.bottomLeft => delta.dx,
      _ => -delta.dx,
    };
    final inwardY = switch (corner) {
      _Corner.topLeft || _Corner.topRight => delta.dy,
      _ => -delta.dy,
    };
    _rawRadius = ((_rawRadius ?? _radii[corner]!) + (inwardX + inwardY) / 2)
        .clamp(0.0, math.min(_width, _height) / 2);
    final snapCorner = switch (corner) {
      _Corner.topLeft => SnapCorner.topLeft,
      _Corner.topRight => SnapCorner.topRight,
      _Corner.bottomRight => SnapCorner.bottomRight,
      _Corner.bottomLeft => SnapCorner.bottomLeft,
    };
    final sourceBounds = SnapRect(
      _center!.dx - _width / 2,
      _center!.dy - _height / 2,
      _width,
      _height,
    );
    final result = _snapSession?.cornerRadius(
      _rawRadius!,
      corner: snapCorner,
      sourceBounds: sourceBounds,
      ownRadii: SnapCornerRadii(
        topLeft: _radii[_Corner.topLeft]!,
        topRight: _radii[_Corner.topRight]!,
        bottomRight: _radii[_Corner.bottomRight]!,
        bottomLeft: _radii[_Corner.bottomLeft]!,
      ),
      allowConcentric: _angle.abs() < .0001,
      bypass: _bypassSnapping,
    );
    final radius = result?.radius ?? _rawRadius!;
    final cornerLocal = Offset(
      corner == _Corner.topLeft || corner == _Corner.bottomLeft
          ? -_width / 2
          : _width / 2,
      corner == _Corner.topLeft || corner == _Corner.topRight
          ? -_height / 2
          : _height / 2,
    );
    final inward = Offset(
      cornerLocal.dx < 0 ? radius : -radius,
      cornerLocal.dy < 0 ? radius : -radius,
    );
    final start = _center! + _toWorldDelta(cornerLocal);
    final end = _center! + _toWorldDelta(cornerLocal + inward);
    setState(() {
      _radii[corner] = radius;
      _guides = result?.snapped == true
          ? [
              SnapGuide(
                kind: result!.match == SnapRadiusMatch.concentric
                    ? SnapGuideKind.concentric
                    : SnapGuideKind.radius,
                axis: SnapAxis.diagonal,
                from: (start.dx, start.dy),
                to: (end.dx, end.dy),
                label: result.label,
              ),
            ]
          : const [];
    });
  }

  void _rotate(Offset globalPosition) {
    final proposed =
        _rotationStart + _pointerAngle(globalPosition) - _pointerStart;
    final result = _snapSession?.rotate(
      proposed,
      sourceBounds: _worldBounds(_center!, _width, _height),
      leverArmPx: _height / 2 + 30,
      bypass: _bypassSnapping,
    );
    final angle = result?.angleRadians ?? proposed;
    final end =
        _center! +
        Offset(math.sin(angle), -math.cos(angle)) * (_height / 2 + 30);
    setState(() {
      _angle = angle;
      _guides = result?.snapped == true
          ? [
              SnapGuide(
                kind: SnapGuideKind.rotation,
                axis: SnapAxis.diagonal,
                from: (_center!.dx, _center!.dy),
                to: (end.dx, end.dy),
                label: result!.label,
              ),
            ]
          : const [];
    });
  }

  double _pointerAngle(Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox;
    final canvasCenter = box.localToGlobal(_center!);
    return math.atan2(
      globalPosition.dy - canvasCenter.dy,
      globalPosition.dx - canvasCenter.dx,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        Theme.of(context).extension<UiLabColors>()?.accent ??
        const Color(0xff2988e5);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        if (_viewport != viewport) {
          final previous = _viewport;
          _center = previous == null
              ? Offset(viewport.width / 2, viewport.height * .43)
              : _center! +
                    Offset(
                      (viewport.width - previous.width) / 2,
                      (viewport.height - previous.height) * .43,
                    );
          _viewport = viewport;
        }
        final availableWidth = math.max(_minimumWidth, viewport.width - 96);
        final availableHeight = math.max(_minimumHeight, viewport.height * .48);
        if (_width > availableWidth) _width = availableWidth;
        if (_height > availableHeight) _height = availableHeight;
        final center = _center!;
        final width = _width;
        final height = _height;
        final referenceTargets = _demoTargets(viewport);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() => _selected = false),
              ),
            ),
            for (final target in referenceTargets)
              Positioned(
                key: ValueKey('snap-${target.id}'),
                left: target.bounds.left,
                top: target.bounds.top,
                width: target.bounds.width,
                height: target.bounds.height,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .09),
                      border: Border.all(color: accent.withValues(alpha: .32)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: center.dx - width / 2 - _margin,
              top: center.dy - height / 2 - _margin,
              width: width + _margin * 2,
              height: height + _margin * 2,
              child: Transform.rotate(
                angle: _angle,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: _margin,
                      top: _margin,
                      width: width,
                      height: height,
                      child: GestureDetector(
                        key: const ValueKey('canvas-object'),
                        onTap: () => setState(() => _selected = true),
                        onPanStart: (details) {
                          _lastPointer = details.globalPosition;
                          _beginSnap();
                        },
                        onPanUpdate: (details) => _move(_globalDelta(details)),
                        onPanEnd: (_) => _endSnap(),
                        onPanCancel: _endSnap,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: .28),
                            borderRadius: widget.supportsCornerRadius
                                ? BorderRadius.only(
                                    topLeft: Radius.circular(
                                      _radii[_Corner.topLeft]!,
                                    ),
                                    topRight: Radius.circular(
                                      _radii[_Corner.topRight]!,
                                    ),
                                    bottomLeft: Radius.circular(
                                      _radii[_Corner.bottomLeft]!,
                                    ),
                                    bottomRight: Radius.circular(
                                      _radii[_Corner.bottomRight]!,
                                    ),
                                  )
                                : BorderRadius.circular(height / 2),
                          ),
                        ),
                      ),
                    ),
                    if (_selected) ...[
                      Positioned(
                        left: _margin,
                        top: _margin,
                        width: width,
                        height: height,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            key: const ValueKey('canvas-bounds'),
                            decoration: BoxDecoration(
                              border: Border.all(color: accent, width: 1.5),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: _margin + width / 2 - .75,
                        top: 15,
                        width: 1.5,
                        height: _margin - 15,
                        child: ColoredBox(color: accent),
                      ),
                      _handle(
                        key: 'canvas-rotate-handle',
                        x: width / 2,
                        y: -30,
                        accent: accent,
                        round: true,
                        size: 18,
                        onPanStart: (details) {
                          _beginSnap();
                          _rotationStart = _angle;
                          _pointerStart = _pointerAngle(details.globalPosition);
                        },
                        onPanUpdate: (details) =>
                            _rotate(details.globalPosition),
                      ),
                      for (final entry
                          in <(String, double, double, Set<_Edge>)>[
                            ('top-left', 0, 0, {_Edge.top, _Edge.left}),
                            ('top', width / 2, 0, {_Edge.top}),
                            ('top-right', width, 0, {_Edge.top, _Edge.right}),
                            ('right', width, height / 2, {_Edge.right}),
                            (
                              'bottom-right',
                              width,
                              height,
                              {_Edge.bottom, _Edge.right},
                            ),
                            ('bottom', width / 2, height, {_Edge.bottom}),
                            (
                              'bottom-left',
                              0,
                              height,
                              {_Edge.bottom, _Edge.left},
                            ),
                            ('left', 0, height / 2, {_Edge.left}),
                          ])
                        _handle(
                          key: 'canvas-resize-${entry.$1}',
                          x: entry.$2,
                          y: entry.$3,
                          accent: accent,
                          onPanStart: (_) => _beginSnap(),
                          onPanUpdate: (details) =>
                              _resize(entry.$4, _globalDelta(details)),
                        ),
                      if (widget.supportsCornerRadius)
                        for (final corner in _Corner.values)
                          _handle(
                            key: 'canvas-radius-${corner.name}',
                            x: switch (corner) {
                              _Corner.topLeft || _Corner.bottomLeft => math.min(
                                15 + _radii[corner]!,
                                width / 2 - 12,
                              ),
                              _ =>
                                width -
                                    math.min(
                                      15 + _radii[corner]!,
                                      width / 2 - 12,
                                    ),
                            },
                            y: switch (corner) {
                              _Corner.topLeft || _Corner.topRight => math.min(
                                15 + _radii[corner]!,
                                height / 2 - 12,
                              ),
                              _ =>
                                height -
                                    math.min(
                                      15 + _radii[corner]!,
                                      height / 2 - 12,
                                    ),
                            },
                            accent: accent,
                            round: true,
                            hollow: true,
                            size: 10,
                            onPanStart: (_) {
                              _beginSnap();
                              _rawRadius = _radii[corner];
                            },
                            onPanUpdate: (details) =>
                                _changeRadius(corner, _globalDelta(details)),
                          ),
                    ],
                  ],
                ),
              ),
            ),
            if (_guides.isNotEmpty)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey('canvas-snap-guides'),
                    painter: _SnapGuidePainter(_guides, accent),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _handle({
    required String key,
    required double x,
    required double y,
    required Color accent,
    required GestureDragUpdateCallback onPanUpdate,
    GestureDragStartCallback? onPanStart,
    bool round = false,
    bool hollow = false,
    double size = 11,
  }) {
    const hitSize = 28.0;
    return Positioned(
      left: _margin + x - hitSize / 2,
      top: _margin + y - hitSize / 2,
      width: hitSize,
      height: hitSize,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) {
          _lastPointer = details.globalPosition;
          onPanStart?.call(details);
        },
        onPanUpdate: onPanUpdate,
        onPanEnd: (_) => _endSnap(),
        onPanCancel: _endSnap,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: hollow ? const Color(0xff171719) : const Color(0xfff4f6fa),
              border: Border.all(color: accent, width: hollow ? 2 : 1.5),
              borderRadius: BorderRadius.circular(round ? size / 2 : 3),
            ),
          ),
        ),
      ),
    );
  }
}

class _SnapGuidePainter extends CustomPainter {
  const _SnapGuidePainter(this.guides, this.accent);

  final List<SnapGuide> guides;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = accent.withValues(alpha: .9)
      ..strokeWidth = 1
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
        canvas.drawCircle(start, 2.5, line);
        if (guide.kind == SnapGuideKind.concentric) {
          canvas.drawCircle(
            end,
            5,
            Paint()
              ..color = accent
              ..strokeWidth = 1.5
              ..style = PaintingStyle.stroke,
          );
        } else {
          canvas.drawCircle(end, 2.5, line);
        }
        if (guide.kind == SnapGuideKind.diagonalSpacing) {
          canvas.drawCircle((start + end) / 2, 2.5, line);
        }
      } else if (guide.kind != SnapGuideKind.alignment) {
        final vector = end - start;
        final normal = guide.axis == SnapAxis.diagonal && vector.distance > 0
            ? Offset(-vector.dy, vector.dx) * (4 / vector.distance)
            : guide.axis == SnapAxis.x
            ? const Offset(0, 4)
            : const Offset(4, 0);
        canvas.drawLine(start - normal, start + normal, line);
        canvas.drawLine(end - normal, end + normal, line);
        if (guide.kind == SnapGuideKind.midpoint) {
          final middle = (start + end) / 2;
          canvas.drawLine(middle - normal, middle + normal, line);
        }
      }
      final label = guide.label;
      if (label == null) continue;
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: accent,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final midpoint = guide.kind == SnapGuideKind.rotation
          ? end
          : (start + end) / 2;
      final origin = switch (guide.axis) {
        SnapAxis.x => midpoint + Offset(-text.width / 2, -text.height - 7),
        SnapAxis.y => midpoint + Offset(7, -text.height / 2),
        SnapAxis.diagonal => midpoint + Offset(7, -text.height - 7),
      };
      final chip = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          origin.dx - 4,
          origin.dy - 2,
          text.width + 8,
          text.height + 4,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(chip, Paint()..color = const Color(0xff171719));
      text.paint(canvas, origin);
    }
  }

  @override
  bool shouldRepaint(covariant _SnapGuidePainter oldDelegate) =>
      oldDelegate.guides != guides || oldDelegate.accent != accent;
}
