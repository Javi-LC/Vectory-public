import 'dart:math' as math;

/// Geometry is in document units. The caller supplies [zoom] in screen pixels
/// per document unit; this module deliberately has no Flutter dependency.
final class SnapRect {
  const SnapRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get centerX => left + width / 2;
  double get centerY => top + height / 2;

  /// Joint bounding box for a multi-selection. Selected node IDs must also
  /// be excluded from targets when opening the session.
  static SnapRect enclosing(Iterable<SnapRect> rects) {
    final iterator = rects.iterator;
    if (!iterator.moveNext()) {
      throw ArgumentError.value(rects, 'rects', 'Selection cannot be empty');
    }
    var left = iterator.current.left;
    var top = iterator.current.top;
    var right = iterator.current.right;
    var bottom = iterator.current.bottom;
    while (iterator.moveNext()) {
      final rect = iterator.current;
      left = math.min(left, rect.left);
      top = math.min(top, rect.top);
      right = math.max(right, rect.right);
      bottom = math.max(bottom, rect.bottom);
    }
    return SnapRect(left, top, right - left, bottom - top);
  }

  SnapRect translate(double dx, double dy) =>
      SnapRect(left + dx, top + dy, width, height);

  SnapRect inflate(double amount) => SnapRect(
    left - amount,
    top - amount,
    width + amount * 2,
    height + amount * 2,
  );

  bool intersects(SnapRect other) =>
      left <= other.right &&
      right >= other.left &&
      top <= other.bottom &&
      bottom >= other.top;
}

final class SnapTarget {
  const SnapTarget({
    required this.id,
    required this.bounds,
    this.visible = true,
    this.locked = false,
    this.angleRadians = 0,
    this.cornerRadii,
    this.localSize,
  });

  final String id;
  final SnapRect bounds;
  final bool visible;
  final bool locked;
  final double angleRadians;
  final SnapCornerRadii? cornerRadii;

  /// Unrotated size when [bounds] is the axis-aligned envelope of a rotation.
  final SnapSize? localSize;
}

final class SnapSize {
  const SnapSize(this.width, this.height);

  final double width;
  final double height;
}

enum SnapCorner { topLeft, topRight, bottomRight, bottomLeft }

final class SnapCornerRadii {
  const SnapCornerRadii({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  const SnapCornerRadii.all(double radius)
    : topLeft = radius,
      topRight = radius,
      bottomRight = radius,
      bottomLeft = radius;

  final double topLeft;
  final double topRight;
  final double bottomRight;
  final double bottomLeft;

  double at(SnapCorner corner) => switch (corner) {
    SnapCorner.topLeft => topLeft,
    SnapCorner.topRight => topRight,
    SnapCorner.bottomRight => bottomRight,
    SnapCorner.bottomLeft => bottomLeft,
  };
}

final class SnapOptions {
  const SnapOptions({
    this.objects = true,
    this.canvas = true,
    this.smartAlignment = true,
    this.equalSpacing = true,
    this.centerBetween = true,
    this.diagonalAlignment = true,
    this.matchSize = true,
    this.snapRotation = true,
    this.matchCornerRadii = true,
    this.concentricCorners = true,
    this.rotationStepDegrees = 45,
    this.lockedTargets = true,
    this.thresholdPx = 6,
    this.releasePx = 10,
    this.maxContextPx = 480,
    this.maxNearbyTargets = 96,
  }) : assert(thresholdPx > 0),
       assert(releasePx >= thresholdPx),
       assert(maxContextPx > 0),
       assert(maxNearbyTargets > 0),
       assert(rotationStepDegrees > 0);

  final bool objects;
  final bool canvas;
  final bool smartAlignment;
  final bool equalSpacing;
  final bool centerBetween;
  final bool diagonalAlignment;
  final bool matchSize;
  final bool snapRotation;
  final bool matchCornerRadii;
  final bool concentricCorners;
  final double rotationStepDegrees;
  final bool lockedTargets;
  final double thresholdPx;
  final double releasePx;
  final double maxContextPx;
  final int maxNearbyTargets;
}

enum SnapAxis { x, y, diagonal }

enum SnapGuideKind {
  alignment,
  spacing,
  midpoint,
  diagonal,
  diagonalSpacing,
  size,
  rotation,
  radius,
  concentric,
}

final class SnapGuide {
  const SnapGuide({
    required this.kind,
    required this.axis,
    required this.from,
    required this.to,
    this.label,
  });

  final SnapGuideKind kind;
  final SnapAxis axis;
  final (double, double) from;
  final (double, double) to;
  final String? label;
}

final class SnapResult {
  const SnapResult({
    required this.bounds,
    required this.guides,
    required this.metrics,
    this.snappedX = false,
    this.snappedY = false,
  });

  final SnapRect bounds;
  final List<SnapGuide> guides;
  final SnapMetrics metrics;
  final bool snappedX;
  final bool snappedY;
}

final class SnapMetrics {
  const SnapMetrics({required this.targetsExamined, required this.candidates});

  final int targetsExamined;
  final int candidates;
}

final class SnapRotationResult {
  const SnapRotationResult({
    required this.angleRadians,
    required this.snapped,
    required this.candidates,
  });

  final double angleRadians;
  final bool snapped;
  final int candidates;

  String get label => '${(angleRadians * 180 / math.pi).round() % 360}°';
}

enum SnapRadiusMatch { sameShape, otherShape, concentric }

final class SnapRadiusResult {
  const SnapRadiusResult({
    required this.radius,
    required this.candidates,
    this.match,
  });

  final double radius;
  final SnapRadiusMatch? match;
  final int candidates;
  bool get snapped => match != null;
  String get label => 'R ${SnapSession._format(radius)}';
}

final class SnapSizeResult {
  const SnapSizeResult({
    required this.width,
    required this.height,
    required this.snappedWidth,
    required this.snappedHeight,
    required this.candidates,
  });

  final double width;
  final double height;
  final bool snappedWidth;
  final bool snappedHeight;
  final int candidates;

  String get widthLabel => SnapSession._format(width);
  String get heightLabel => SnapSession._format(height);
}

final class SnapResizeEdges {
  const SnapResizeEdges({
    this.left = false,
    this.top = false,
    this.right = false,
    this.bottom = false,
  });

  final bool left;
  final bool top;
  final bool right;
  final bool bottom;
}

/// Builds a compact spatial index once per gesture, then scores only nearby
/// targets on each pointer update. The document itself is never mutated here.
final class SnapEngine {
  const SnapEngine();

  SnapSession begin({
    required SnapRect canvas,
    required Iterable<SnapTarget> targets,
    required Set<String> selectedIds,
    required double zoom,
    SnapOptions options = const SnapOptions(),
  }) {
    if (!zoom.isFinite || zoom <= 0) {
      throw ArgumentError.value(zoom, 'zoom', 'Must be finite and positive');
    }
    return SnapSession._(
      canvas: canvas,
      targets: targets.where(
        (target) =>
            target.visible &&
            !selectedIds.contains(target.id) &&
            (options.lockedTargets || !target.locked),
      ),
      zoom: zoom,
      options: options,
    );
  }
}

final class SnapSession {
  SnapSession._({
    required this.canvas,
    required Iterable<SnapTarget> targets,
    required this.zoom,
    required this.options,
  }) : _index = _SpatialIndex(targets, 160 / zoom);

  final SnapRect canvas;
  final double zoom;
  final SnapOptions options;
  final _SpatialIndex _index;
  String? _lockedX;
  String? _lockedY;
  String? _lockedDiagonal;
  String? _lockedRotation;
  String? _lockedRadius;
  String? _lockedWidth;
  String? _lockedHeight;

  SnapResult move(SnapRect proposed, {bool bypass = false}) =>
      _resolve(proposed, resize: null, bypass: bypass);

  SnapResult resize(
    SnapRect proposed, {
    required SnapResizeEdges edges,
    bool bypass = false,
  }) => _resolve(proposed, resize: edges, bypass: bypass);

  void clear() {
    _lockedX = null;
    _lockedY = null;
    _lockedDiagonal = null;
    _lockedRotation = null;
    _lockedRadius = null;
    _lockedWidth = null;
    _lockedHeight = null;
  }

  /// Matches local dimensions during rotated resize. The caller keeps the
  /// dragged opposite edge fixed when applying the returned dimensions.
  SnapSizeResult matchSize(
    double proposedWidth,
    double proposedHeight, {
    required SnapRect sourceBounds,
    required bool changeWidth,
    required bool changeHeight,
    double minWidth = 0,
    double minHeight = 0,
    bool bypass = false,
  }) {
    if (!proposedWidth.isFinite ||
        !proposedHeight.isFinite ||
        proposedWidth <= 0 ||
        proposedHeight <= 0) {
      throw ArgumentError('Proposed size must be finite and positive');
    }
    if (bypass || !options.matchSize || !options.objects) {
      _lockedWidth = null;
      _lockedHeight = null;
      return SnapSizeResult(
        width: proposedWidth,
        height: proposedHeight,
        snappedWidth: false,
        snappedHeight: false,
        candidates: 0,
      );
    }
    final widths = <_ScalarCandidate>[];
    final heights = <_ScalarCandidate>[];
    for (final target in _nearby(sourceBounds, limit: 24)) {
      final size =
          target.localSize ??
          SnapSize(target.bounds.width, target.bounds.height);
      if (changeWidth) {
        final error = (size.width - proposedWidth).abs() * zoom;
        if (size.width > 0 &&
            size.width >= minWidth &&
            error <= options.releasePx) {
          widths.add(
            _ScalarCandidate(
              id: 'size:width:${target.id}',
              value: size.width,
              distancePx: error,
              penalty: 0,
            ),
          );
        }
      }
      if (changeHeight) {
        final error = (size.height - proposedHeight).abs() * zoom;
        if (size.height > 0 &&
            size.height >= minHeight &&
            error <= options.releasePx) {
          heights.add(
            _ScalarCandidate(
              id: 'size:height:${target.id}',
              value: size.height,
              distancePx: error,
              penalty: 0,
            ),
          );
        }
      }
    }
    final width = _chooseScalar(widths, _lockedWidth);
    final height = _chooseScalar(heights, _lockedHeight);
    _lockedWidth = width?.id;
    _lockedHeight = height?.id;
    return SnapSizeResult(
      width: width?.value ?? proposedWidth,
      height: height?.value ?? proposedHeight,
      snappedWidth: width != null,
      snappedHeight: height != null,
      candidates: widths.length + heights.length,
    );
  }

  SnapRotationResult rotate(
    double proposedRadians, {
    required SnapRect sourceBounds,
    required double leverArmPx,
    bool bypass = false,
  }) {
    if (!proposedRadians.isFinite || !leverArmPx.isFinite || leverArmPx <= 0) {
      throw ArgumentError('Angle must be finite and lever arm positive');
    }
    if (bypass || !options.snapRotation) {
      _lockedRotation = null;
      return SnapRotationResult(
        angleRadians: proposedRadians,
        snapped: false,
        candidates: 0,
      );
    }
    final candidates = <_ScalarCandidate>[];
    final step = options.rotationStepDegrees * math.pi / 180;
    final nearestStep = (proposedRadians / step).round();
    for (var index = nearestStep - 1; index <= nearestStep + 1; index++) {
      final angle = index * step;
      final error = (angle - proposedRadians).abs() * leverArmPx;
      if (error > options.releasePx) continue;
      candidates.add(
        _ScalarCandidate(
          id: 'rotation:step:$index',
          value: angle,
          distancePx: error,
          penalty: .4,
        ),
      );
    }
    final nearby = options.objects
        ? _nearby(sourceBounds, limit: 24)
        : const <SnapTarget>[];
    for (final target in nearby) {
      final turns = ((proposedRadians - target.angleRadians) / (math.pi * 2))
          .round();
      final angle = target.angleRadians + turns * math.pi * 2;
      final error = (angle - proposedRadians).abs() * leverArmPx;
      if (error > options.releasePx) continue;
      candidates.add(
        _ScalarCandidate(
          id: 'rotation:object:${target.id}',
          value: angle,
          distancePx: error,
          penalty: .1,
        ),
      );
    }
    final best = _chooseScalar(candidates, _lockedRotation);
    _lockedRotation = best?.id;
    return SnapRotationResult(
      angleRadians: best?.value ?? proposedRadians,
      snapped: best != null,
      candidates: candidates.length,
    );
  }

  SnapRadiusResult cornerRadius(
    double proposedRadius, {
    required SnapCorner corner,
    required SnapRect sourceBounds,
    required SnapCornerRadii ownRadii,
    bool allowConcentric = true,
    bool bypass = false,
  }) {
    if (!proposedRadius.isFinite) {
      throw ArgumentError.value(proposedRadius, 'proposedRadius');
    }
    final maximum = math.min(sourceBounds.width, sourceBounds.height) / 2;
    final proposed = proposedRadius.clamp(0.0, maximum);
    if (bypass || (!options.matchCornerRadii && !options.concentricCorners)) {
      _lockedRadius = null;
      return SnapRadiusResult(radius: proposed, candidates: 0);
    }
    final candidates = <_ScalarCandidate>[];
    void add(String id, double value, double penalty, SnapRadiusMatch match) {
      if (!value.isFinite || value < 0 || value > maximum) return;
      final error = (value - proposed).abs() * zoom;
      if (error > options.releasePx) return;
      candidates.add(
        _ScalarCandidate(
          id: id,
          value: value,
          distancePx: error,
          penalty: penalty,
          radiusMatch: match,
        ),
      );
    }

    if (options.matchCornerRadii) {
      for (final other in SnapCorner.values) {
        if (other == corner) continue;
        add(
          'radius:self:${corner.name}:${other.name}',
          ownRadii.at(other),
          .15,
          SnapRadiusMatch.sameShape,
        );
      }
    }
    final nearby = options.objects
        ? _nearby(sourceBounds, limit: 24)
        : const <SnapTarget>[];
    for (final target in nearby) {
      final radii = target.cornerRadii;
      if (radii == null) continue;
      if (options.matchCornerRadii) {
        for (final targetCorner in SnapCorner.values) {
          add(
            'radius:${target.id}:${targetCorner.name}',
            radii.at(targetCorner),
            .5,
            SnapRadiusMatch.otherShape,
          );
        }
      }
      // Curvature centers from an AABB are only valid for unrotated targets.
      if (options.concentricCorners &&
          allowConcentric &&
          target.angleRadians.abs() < .0001) {
        final targetCenter = _curvatureCenter(
          target.bounds,
          corner,
          radii.at(corner),
        );
        final sourcePoint = _curvatureCenter(sourceBounds, corner, 0);
        final signX =
            corner == SnapCorner.topLeft || corner == SnapCorner.bottomLeft
            ? 1.0
            : -1.0;
        final signY =
            corner == SnapCorner.topLeft || corner == SnapCorner.topRight
            ? 1.0
            : -1.0;
        final radiusX = (targetCenter.$1 - sourcePoint.$1) * signX;
        final radiusY = (targetCenter.$2 - sourcePoint.$2) * signY;
        if ((radiusX - radiusY).abs() * zoom <= options.thresholdPx) {
          add(
            'radius:${target.id}:${corner.name}:concentric',
            (radiusX + radiusY) / 2,
            0,
            SnapRadiusMatch.concentric,
          );
        }
      }
    }
    final best = _chooseScalar(candidates, _lockedRadius);
    _lockedRadius = best?.id;
    return SnapRadiusResult(
      radius: best?.value ?? proposed,
      match: best?.radiusMatch,
      candidates: candidates.length,
    );
  }

  List<SnapTarget> _nearby(SnapRect bounds, {required int limit}) =>
      _index.query(
        bounds.inflate(options.maxContextPx / zoom),
        limit: limit,
        centerX: bounds.centerX,
        centerY: bounds.centerY,
      );

  _ScalarCandidate? _chooseScalar(
    List<_ScalarCandidate> candidates,
    String? lockedId,
  ) {
    for (final candidate in candidates) {
      if (candidate.id == lockedId &&
          candidate.distancePx <= options.releasePx) {
        return candidate;
      }
    }
    _ScalarCandidate? best;
    var bestScore = double.infinity;
    for (final candidate in candidates) {
      if (candidate.distancePx > options.thresholdPx) continue;
      final score = candidate.distancePx + candidate.penalty;
      if (score < bestScore) {
        best = candidate;
        bestScore = score;
      }
    }
    return best;
  }

  static (double, double) _curvatureCenter(
    SnapRect bounds,
    SnapCorner corner,
    double radius,
  ) => (
    corner == SnapCorner.topLeft || corner == SnapCorner.bottomLeft
        ? bounds.left + radius
        : bounds.right - radius,
    corner == SnapCorner.topLeft || corner == SnapCorner.topRight
        ? bounds.top + radius
        : bounds.bottom - radius,
  );

  SnapResult _resolve(
    SnapRect proposed, {
    required SnapResizeEdges? resize,
    required bool bypass,
  }) {
    if (bypass) {
      clear();
      return SnapResult(
        bounds: proposed,
        guides: const [],
        metrics: const SnapMetrics(targetsExamined: 0, candidates: 0),
      );
    }
    final nearby = _index.query(
      proposed.inflate(options.maxContextPx / zoom),
      limit: options.maxNearbyTargets,
      centerX: proposed.centerX,
      centerY: proposed.centerY,
    );
    final x = <_Candidate>[];
    final y = <_Candidate>[];
    final diagonal = <_DiagonalCandidate>[];
    if (options.objects) {
      for (final target in nearby) {
        _addAlignment(proposed, target, SnapAxis.x, resize, x);
        _addAlignment(proposed, target, SnapAxis.y, resize, y);
        if (resize != null && options.matchSize) {
          _addSize(proposed, target, SnapAxis.x, resize, x);
          _addSize(proposed, target, SnapAxis.y, resize, y);
        }
      }
    }
    if (resize == null && options.equalSpacing && options.objects) {
      _addSpacing(proposed, nearby, SnapAxis.x, x);
      _addSpacing(proposed, nearby, SnapAxis.y, y);
    }
    if (resize == null && options.centerBetween && options.objects) {
      _addMidpoints(proposed, nearby, SnapAxis.x, x);
      _addMidpoints(proposed, nearby, SnapAxis.y, y);
    }
    if (resize == null && options.diagonalAlignment && options.objects) {
      _addDiagonals(proposed, nearby, diagonal);
    }
    if (options.canvas) {
      _addAlignment(
        proposed,
        SnapTarget(id: '@canvas', bounds: canvas),
        SnapAxis.x,
        resize,
        x,
      );
      _addAlignment(
        proposed,
        SnapTarget(id: '@canvas', bounds: canvas),
        SnapAxis.y,
        resize,
        y,
      );
    }
    var bestX = _choose(x, _lockedX);
    var bestY = _choose(y, _lockedY);
    final bestDiagonal = _chooseDiagonal(diagonal, _lockedDiagonal);
    final axisDx = bestX?.correction ?? 0;
    final axisDy = bestY?.correction ?? 0;
    final axisCorrectionPx =
        math.sqrt(axisDx * axisDx + axisDy * axisDy) * zoom;
    final useDiagonal =
        bestDiagonal != null &&
        (bestDiagonal.id == _lockedDiagonal ||
            (bestDiagonal.mode != _DiagonalMode.line &&
                _lockedX == null &&
                _lockedY == null &&
                axisCorrectionPx > .25 &&
                bestDiagonal.screenDistance <= axisCorrectionPx + 2) ||
            (bestX == null && bestY == null));
    if (useDiagonal) {
      bestX = null;
      bestY = null;
    }
    _lockedX = bestX?.id;
    _lockedY = bestY?.id;
    _lockedDiagonal = useDiagonal ? bestDiagonal.id : null;
    final dx = useDiagonal ? bestDiagonal.correctionX : bestX?.correction ?? 0;
    final dy = useDiagonal ? bestDiagonal.correctionY : bestY?.correction ?? 0;
    final result = resize == null
        ? proposed.translate(dx, dy)
        : _resizeRect(proposed, resize, dx, dy);
    final guides = <SnapGuide>[];
    if (bestX != null) guides.addAll(_guides(bestX, result, nearby));
    if (bestY != null) guides.addAll(_guides(bestY, result, nearby));
    if (useDiagonal) {
      guides.add(
        SnapGuide(
          kind: switch (bestDiagonal.mode) {
            _DiagonalMode.line => SnapGuideKind.diagonal,
            _DiagonalMode.midpoint => SnapGuideKind.midpoint,
            _DiagonalMode.repeat => SnapGuideKind.diagonalSpacing,
          },
          axis: SnapAxis.diagonal,
          from: bestDiagonal.guideFrom,
          to: bestDiagonal.guideTo ?? (result.centerX, result.centerY),
          label: bestDiagonal.label,
        ),
      );
    }
    return SnapResult(
      bounds: result,
      guides: guides,
      snappedX: bestX != null || useDiagonal,
      snappedY: bestY != null || useDiagonal,
      metrics: SnapMetrics(
        targetsExamined: nearby.length,
        candidates: x.length + y.length + diagonal.length,
      ),
    );
  }

  void _addAlignment(
    SnapRect source,
    SnapTarget target,
    SnapAxis axis,
    SnapResizeEdges? resize,
    List<_Candidate> output,
  ) {
    final isX = axis == SnapAxis.x;
    final sourceAnchors = _anchors(source, axis);
    final targetAnchors = _anchors(target.bounds, axis);
    final moving = resize == null
        ? const [0, 1, 2]
        : isX
        ? [if (resize.left) 0, if (resize.right) 2]
        : [if (resize.top) 0, if (resize.bottom) 2];
    for (final from in moving) {
      for (var to = 0; to < 3; to++) {
        // Resize snaps the moving edge only. During moves, all edge/center
        // combinations are useful, including an edge against its opposite.
        final correction = targetAnchors[to] - sourceAnchors[from];
        if (correction.abs() * zoom > options.releasePx) continue;
        final sameAnchor = from == to;
        final kind = target.id == '@canvas' ? _Kind.canvas : _Kind.alignment;
        output.add(
          _Candidate(
            id: '${target.id}:${axis.name}:$from:$to',
            axis: axis,
            kind: kind,
            correction: correction,
            penalty: target.id == '@canvas'
                ? 1.2
                : sameAnchor
                ? 0
                : .3,
            target: target.bounds,
            anchor: targetAnchors[to],
            targetId: target.id,
            relatedCount: 1,
          ),
        );
      }
    }
  }

  void _addSize(
    SnapRect source,
    SnapTarget target,
    SnapAxis axis,
    SnapResizeEdges resize,
    List<_Candidate> output,
  ) {
    final isX = axis == SnapAxis.x;
    final movingStart = isX ? resize.left : resize.top;
    final movingEnd = isX ? resize.right : resize.bottom;
    if (!movingStart && !movingEnd) return;
    final targetSize = isX ? target.bounds.width : target.bounds.height;
    final sourceSize = isX ? source.width : source.height;
    final correction = (targetSize - sourceSize) * (movingStart ? -1 : 1);
    if (correction.abs() * zoom > options.releasePx) return;
    output.add(
      _Candidate(
        id: '${target.id}:${axis.name}:size:${movingStart ? 'start' : 'end'}',
        axis: axis,
        kind: _Kind.size,
        correction: correction,
        penalty: .25,
        target: target.bounds,
        anchor: movingStart
            ? (isX ? source.right - targetSize : source.bottom - targetSize)
            : (isX ? source.left + targetSize : source.top + targetSize),
        targetId: target.id,
        relatedCount: 1,
        label: _format(targetSize),
      ),
    );
  }

  void _addSpacing(
    SnapRect source,
    List<SnapTarget> nearby,
    SnapAxis axis,
    List<_Candidate> output,
  ) {
    final isX = axis == SnapAxis.x;
    final sorted = [...nearby]
      ..sort(
        (a, b) => (isX ? a.bounds.left : a.bounds.top).compareTo(
          isX ? b.bounds.left : b.bounds.top,
        ),
      );
    // Consider immediate neighbours in each visual row/column. This avoids
    // quadratic pair generation in a dense canvas.
    for (var i = 0; i < sorted.length - 1; i++) {
      final first = sorted[i].bounds;
      for (var j = i + 1; j < math.min(i + 5, sorted.length); j++) {
        final second = sorted[j].bounds;
        if (!_shareCrossAxis(first, second, axis)) continue;
        final sourceCross = isX ? source.centerY : source.centerX;
        final pairCross = isX
            ? (first.centerY + second.centerY) / 2
            : (first.centerX + second.centerX) / 2;
        if ((sourceCross - pairCross).abs() * zoom > options.maxContextPx / 2) {
          continue;
        }
        final firstEnd = isX ? first.right : first.bottom;
        final secondStart = isX ? second.left : second.top;
        final gap = secondStart - firstEnd;
        if (gap < 0 || gap * zoom > options.maxContextPx) continue;
        final sourceStart = isX ? source.left : source.top;
        final sourceEnd = isX ? source.right : source.bottom;
        final sourceSize = isX ? source.width : source.height;
        final patterns = <(String, double, double)>[
          ('after', (isX ? second.right : second.bottom) + gap, gap),
          ('before', (isX ? first.left : first.top) - gap - sourceSize, gap),
        ];
        if (gap >= sourceSize) {
          patterns.add((
            'between',
            firstEnd + (gap - sourceSize) / 2,
            (gap - sourceSize) / 2,
          ));
        }
        for (final (placement, desired, shownGap) in patterns) {
          final correction = desired - sourceStart;
          if (correction.abs() * zoom > options.releasePx) continue;
          // A continuation is only useful when the moving object is outside
          // the existing pair; the between case must remain in its slot.
          if (placement == 'after' && sourceEnd <= secondStart) continue;
          if (placement == 'before' && sourceStart >= firstEnd) continue;
          if (placement == 'between' &&
              (sourceStart >= secondStart || sourceEnd <= firstEnd)) {
            continue;
          }
          output.add(
            _Candidate(
              id: '${sorted[i].id}:${sorted[j].id}:${axis.name}:$placement',
              axis: axis,
              kind: _Kind.spacing,
              correction: correction,
              penalty: .8,
              target: first,
              secondTarget: second,
              anchor: desired,
              targetId: sorted[j].id,
              relatedCount: 2,
              label: _format(shownGap),
              placement: placement,
            ),
          );
        }
      }
    }
  }

  void _addMidpoints(
    SnapRect source,
    List<SnapTarget> nearby,
    SnapAxis axis,
    List<_Candidate> output,
  ) {
    final isX = axis == SnapAxis.x;
    final sorted = [...nearby]
      ..sort(
        (a, b) => (isX ? a.bounds.centerX : a.bounds.centerY).compareTo(
          isX ? b.bounds.centerX : b.bounds.centerY,
        ),
      );
    for (var i = 0; i < sorted.length - 1; i++) {
      final first = sorted[i].bounds;
      for (var j = i + 1; j < math.min(i + 5, sorted.length); j++) {
        final second = sorted[j].bounds;
        final firstAlong = isX ? first.centerX : first.centerY;
        final secondAlong = isX ? second.centerX : second.centerY;
        if ((secondAlong - firstAlong) * zoom < 48) continue;
        if ((secondAlong - firstAlong) * zoom > options.maxContextPx * 2) break;
        final firstCross = isX ? first.centerY : first.centerX;
        final secondCross = isX ? second.centerY : second.centerX;
        if (!_shareCrossAxis(first, second, axis)) continue;
        final sourceCross = isX ? source.centerY : source.centerX;
        if ((sourceCross - (firstCross + secondCross) / 2).abs() * zoom >
            options.maxContextPx / 2) {
          continue;
        }
        final sourceAlong = isX ? source.centerX : source.centerY;
        if (sourceAlong <= firstAlong || sourceAlong >= secondAlong) continue;
        final midpoint = (firstAlong + secondAlong) / 2;
        final correction = midpoint - sourceAlong;
        if (correction.abs() * zoom > options.releasePx) continue;
        output.add(
          _Candidate(
            id: '${sorted[i].id}:${sorted[j].id}:${axis.name}:midpoint',
            axis: axis,
            kind: _Kind.midpoint,
            correction: correction,
            penalty: 1.1,
            target: first,
            secondTarget: second,
            anchor: midpoint,
            targetId: sorted[j].id,
            relatedCount: 2,
            label: 'Centro',
          ),
        );
      }
    }
  }

  bool _shareCrossAxis(SnapRect first, SnapRect second, SnapAxis axis) {
    final isX = axis == SnapAxis.x;
    final firstStart = isX ? first.top : first.left;
    final firstEnd = isX ? first.bottom : first.right;
    final secondStart = isX ? second.top : second.left;
    final secondEnd = isX ? second.bottom : second.right;
    final overlap =
        math.min(firstEnd, secondEnd) - math.max(firstStart, secondStart);
    return overlap * zoom >= 12 ||
        ((firstStart + firstEnd - secondStart - secondEnd) / 2).abs() * zoom <=
            16 ||
        (firstStart - secondStart).abs() * zoom <= 6 ||
        (firstEnd - secondEnd).abs() * zoom <= 6;
  }

  void _addDiagonals(
    SnapRect source,
    List<SnapTarget> nearby,
    List<_DiagonalCandidate> output,
  ) {
    final closest = [...nearby]
      ..sort((a, b) {
        final ax = a.bounds.centerX - source.centerX;
        final ay = a.bounds.centerY - source.centerY;
        final bx = b.bounds.centerX - source.centerX;
        final by = b.bounds.centerY - source.centerY;
        return (ax * ax + ay * ay).compareTo(bx * bx + by * by);
      });
    for (final target in closest.take(8)) {
      final dx = source.centerX - target.bounds.centerX;
      final dy = source.centerY - target.bounds.centerY;
      if (dx.abs() * zoom < 24 || dy.abs() * zoom < 24) continue;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance * zoom > options.maxContextPx) continue;
      for (final slope in [-1.0, 1.0]) {
        final signedDistance = (dy - slope * dx) / math.sqrt2;
        final screenDistance = signedDistance.abs() * zoom;
        if (screenDistance > options.releasePx) continue;
        output.add(
          _DiagonalCandidate(
            id: '${target.id}:diagonal:${slope > 0 ? 'down' : 'up'}',
            target: target.bounds,
            correctionX: slope * signedDistance / math.sqrt2,
            correctionY: -signedDistance / math.sqrt2,
            screenDistance: screenDistance,
            targetDistancePx: distance * zoom,
            mode: _DiagonalMode.line,
            guideFrom: (target.bounds.centerX, target.bounds.centerY),
            label: '45°',
          ),
        );
      }
    }
    final closePairs = closest.take(8).toList();
    for (var i = 0; i < closePairs.length - 1; i++) {
      for (var j = i + 1; j < closePairs.length; j++) {
        final a = closePairs[i].id.compareTo(closePairs[j].id) <= 0
            ? closePairs[i]
            : closePairs[j];
        final b = identical(a, closePairs[i]) ? closePairs[j] : closePairs[i];
        final ax = a.bounds.centerX;
        final ay = a.bounds.centerY;
        final bx = b.bounds.centerX;
        final by = b.bounds.centerY;
        final vx = bx - ax;
        final vy = by - ay;
        if (vx.abs() * zoom < 24 || vy.abs() * zoom < 24) continue;
        final pairDistance = math.sqrt(vx * vx + vy * vy);
        if (pairDistance * zoom < 48 ||
            pairDistance * zoom > options.maxContextPx / 2) {
          continue;
        }
        final ratio = vx.abs() / vy.abs();
        if (ratio < .4 || ratio > 2.5) continue;

        void addPoint({
          required String relation,
          required _DiagonalMode mode,
          required double desiredX,
          required double desiredY,
          required (double, double) guideFrom,
          required (double, double) guideTo,
          required String label,
        }) {
          final correctionX = desiredX - source.centerX;
          final correctionY = desiredY - source.centerY;
          final distancePx =
              math.sqrt(correctionX * correctionX + correctionY * correctionY) *
              zoom;
          if (distancePx > options.releasePx) return;
          output.add(
            _DiagonalCandidate(
              id: '${a.id}:${b.id}:diagonal:$relation',
              target: a.bounds,
              correctionX: correctionX,
              correctionY: correctionY,
              screenDistance: distancePx,
              targetDistancePx: pairDistance * zoom,
              mode: mode,
              guideFrom: guideFrom,
              guideTo: guideTo,
              label: label,
            ),
          );
        }

        if (options.centerBetween) {
          addPoint(
            relation: 'midpoint',
            mode: _DiagonalMode.midpoint,
            desiredX: (ax + bx) / 2,
            desiredY: (ay + by) / 2,
            guideFrom: (ax, ay),
            guideTo: (bx, by),
            label: 'Centro',
          );
        }
        if (options.equalSpacing) {
          final label = _format(pairDistance);
          addPoint(
            relation: 'after',
            mode: _DiagonalMode.repeat,
            desiredX: bx + vx,
            desiredY: by + vy,
            guideFrom: (ax, ay),
            guideTo: (bx + vx, by + vy),
            label: label,
          );
          addPoint(
            relation: 'before',
            mode: _DiagonalMode.repeat,
            desiredX: ax - vx,
            desiredY: ay - vy,
            guideFrom: (ax - vx, ay - vy),
            guideTo: (bx, by),
            label: label,
          );
        }
      }
    }
  }

  _DiagonalCandidate? _chooseDiagonal(
    List<_DiagonalCandidate> candidates,
    String? lockedId,
  ) {
    for (final candidate in candidates) {
      if (candidate.id == lockedId &&
          candidate.screenDistance <= options.releasePx) {
        return candidate;
      }
    }
    _DiagonalCandidate? best;
    var bestScore = double.infinity;
    for (final candidate in candidates) {
      if (candidate.screenDistance > options.thresholdPx) continue;
      final score =
          candidate.screenDistance +
          candidate.targetDistancePx *
              (candidate.mode == _DiagonalMode.line ? .004 : .001) +
          switch (candidate.mode) {
            _DiagonalMode.line => .7,
            _DiagonalMode.midpoint => .05,
            _DiagonalMode.repeat => .15,
          };
      if (score < bestScore) {
        best = candidate;
        bestScore = score;
      }
    }
    return best;
  }

  _Candidate? _choose(List<_Candidate> candidates, String? lockedId) {
    for (final candidate in candidates) {
      if (candidate.id == lockedId &&
          candidate.correction.abs() * zoom <= options.releasePx) {
        return candidate;
      }
    }
    _Candidate? best;
    var bestScore = double.infinity;
    for (final candidate in candidates) {
      final distance = candidate.correction.abs() * zoom;
      if (distance > options.thresholdPx) continue;
      final score =
          distance +
          candidate.penalty -
          math.min(candidate.relatedCount - 1, 3) * .05;
      if (score < bestScore) {
        best = candidate;
        bestScore = score;
      }
    }
    return best;
  }

  List<SnapGuide> _guides(
    _Candidate candidate,
    SnapRect source,
    List<SnapTarget> nearby,
  ) {
    final isX = candidate.axis == SnapAxis.x;
    if (candidate.kind == _Kind.midpoint) {
      final first = candidate.target;
      final second = candidate.secondTarget!;
      final cross = isX
          ? (first.centerY + second.centerY) / 2
          : (first.centerX + second.centerX) / 2;
      final sourceCross = isX ? source.centerY : source.centerX;
      return [
        SnapGuide(
          kind: SnapGuideKind.midpoint,
          axis: candidate.axis,
          from: (first.centerX, first.centerY),
          to: (second.centerX, second.centerY),
          label: candidate.label,
        ),
        if ((sourceCross - cross).abs() * zoom > 2)
          SnapGuide(
            kind: SnapGuideKind.alignment,
            axis: candidate.axis,
            from: isX ? (candidate.anchor, cross) : (cross, candidate.anchor),
            to: isX
                ? (candidate.anchor, sourceCross)
                : (sourceCross, candidate.anchor),
          ),
      ];
    }
    if (candidate.kind == _Kind.spacing) {
      final first = candidate.target;
      final second = candidate.secondTarget!;
      final cross = isX
          ? (source.centerY + first.centerY + second.centerY) / 3
          : (source.centerX + first.centerX + second.centerX) / 3;
      final intervals = switch (candidate.placement) {
        'after' => [
          (isX ? first.right : first.bottom, isX ? second.left : second.top),
          (isX ? second.right : second.bottom, isX ? source.left : source.top),
        ],
        'before' => [
          (isX ? source.right : source.bottom, isX ? first.left : first.top),
          (isX ? first.right : first.bottom, isX ? second.left : second.top),
        ],
        _ => [
          (isX ? first.right : first.bottom, isX ? source.left : source.top),
          (isX ? source.right : source.bottom, isX ? second.left : second.top),
        ],
      };
      return [
        for (final (start, end) in intervals)
          SnapGuide(
            kind: SnapGuideKind.spacing,
            axis: candidate.axis,
            from: isX ? (start, cross) : (cross, start),
            to: isX ? (end, cross) : (cross, end),
            label: candidate.label,
          ),
      ];
    }
    if (candidate.kind == _Kind.size) {
      final coordinate = isX
          ? source.bottom + 12 / zoom
          : source.right + 12 / zoom;
      return [
        SnapGuide(
          kind: SnapGuideKind.size,
          axis: candidate.axis,
          from: isX ? (source.left, coordinate) : (coordinate, source.top),
          to: isX ? (source.right, coordinate) : (coordinate, source.bottom),
          label: candidate.label,
        ),
      ];
    }
    var start = isX ? source.top : source.left;
    var end = isX ? source.bottom : source.right;
    if (candidate.kind == _Kind.canvas) {
      start = isX ? canvas.top : canvas.left;
      end = isX ? canvas.bottom : canvas.right;
    } else {
      final guideTargets = options.smartAlignment
          ? nearby
          : [SnapTarget(id: candidate.targetId, bounds: candidate.target)];
      for (final target in guideTargets) {
        final anchors = _anchors(target.bounds, candidate.axis);
        if (!anchors.any(
          (value) => (value - candidate.anchor).abs() * zoom < .75,
        )) {
          continue;
        }
        start = math.min(start, isX ? target.bounds.top : target.bounds.left);
        end = math.max(end, isX ? target.bounds.bottom : target.bounds.right);
      }
    }
    return [
      SnapGuide(
        kind: SnapGuideKind.alignment,
        axis: candidate.axis,
        from: isX ? (candidate.anchor, start) : (start, candidate.anchor),
        to: isX ? (candidate.anchor, end) : (end, candidate.anchor),
      ),
    ];
  }

  static SnapRect _resizeRect(
    SnapRect rect,
    SnapResizeEdges edges,
    double dx,
    double dy,
  ) {
    final left = rect.left + (edges.left ? dx : 0);
    final right = rect.right + (edges.right ? dx : 0);
    final top = rect.top + (edges.top ? dy : 0);
    final bottom = rect.bottom + (edges.bottom ? dy : 0);
    return SnapRect(left, top, right - left, bottom - top);
  }

  static List<double> _anchors(SnapRect rect, SnapAxis axis) =>
      axis == SnapAxis.x
      ? [rect.left, rect.centerX, rect.right]
      : [rect.top, rect.centerY, rect.bottom];

  static String _format(double value) =>
      value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1);
}

enum _Kind { alignment, spacing, midpoint, size, canvas }

enum _DiagonalMode { line, midpoint, repeat }

final class _ScalarCandidate {
  const _ScalarCandidate({
    required this.id,
    required this.value,
    required this.distancePx,
    required this.penalty,
    this.radiusMatch,
  });

  final String id;
  final double value;
  final double distancePx;
  final double penalty;
  final SnapRadiusMatch? radiusMatch;
}

final class _DiagonalCandidate {
  const _DiagonalCandidate({
    required this.id,
    required this.target,
    required this.correctionX,
    required this.correctionY,
    required this.screenDistance,
    required this.targetDistancePx,
    required this.mode,
    required this.guideFrom,
    required this.label,
    this.guideTo,
  });

  final String id;
  final SnapRect target;
  final double correctionX;
  final double correctionY;
  final double screenDistance;
  final double targetDistancePx;
  final _DiagonalMode mode;
  final (double, double) guideFrom;
  final (double, double)? guideTo;
  final String label;
}

final class _Candidate {
  const _Candidate({
    required this.id,
    required this.axis,
    required this.kind,
    required this.correction,
    required this.penalty,
    required this.target,
    required this.anchor,
    required this.targetId,
    required this.relatedCount,
    this.secondTarget,
    this.label,
    this.placement,
  });

  final String id;
  final SnapAxis axis;
  final _Kind kind;
  final double correction;
  final double penalty;
  final SnapRect target;
  final SnapRect? secondTarget;
  final double anchor;
  final String targetId;
  final int relatedCount;
  final String? label;
  final String? placement;
}

final class _SpatialIndex {
  _SpatialIndex(Iterable<SnapTarget> targets, this.cellSize) {
    for (final target in targets) {
      final rect = target.bounds;
      final left = (rect.left / cellSize).floor();
      final right = (rect.right / cellSize).floor();
      final top = (rect.top / cellSize).floor();
      final bottom = (rect.bottom / cellSize).floor();
      // Huge targets go in a separate small list instead of occupying an
      // unbounded number of cells.
      if ((right - left + 1) * (bottom - top + 1) > 64) {
        _large.add(target);
        continue;
      }
      for (var x = left; x <= right; x++) {
        for (var y = top; y <= bottom; y++) {
          _cells.putIfAbsent((x, y), () => []).add(target);
        }
      }
    }
  }

  final double cellSize;
  final Map<(int, int), List<SnapTarget>> _cells = {};
  final List<SnapTarget> _large = [];

  List<SnapTarget> query(
    SnapRect area, {
    required int limit,
    required double centerX,
    required double centerY,
  }) {
    final seen = <String>{};
    final found = <SnapTarget>[];
    final centerCellX = (centerX / cellSize).floor();
    final centerCellY = (centerY / cellSize).floor();
    final minX = (area.left / cellSize).floor();
    final maxX = (area.right / cellSize).floor();
    final minY = (area.top / cellSize).floor();
    final maxY = (area.bottom / cellSize).floor();
    final maxRing = math.max(
      math.max((centerCellX - minX).abs(), (maxX - centerCellX).abs()),
      math.max((centerCellY - minY).abs(), (maxY - centerCellY).abs()),
    );
    void add(SnapTarget target) {
      if (found.length < limit &&
          seen.add(target.id) &&
          target.bounds.intersects(area)) {
        found.add(target);
      }
    }

    for (var ring = 0; ring <= maxRing && found.length < limit; ring++) {
      for (
        var x = math.max(minX, centerCellX - ring);
        x <= math.min(maxX, centerCellX + ring) && found.length < limit;
        x++
      ) {
        for (
          var y = math.max(minY, centerCellY - ring);
          y <= math.min(maxY, centerCellY + ring) && found.length < limit;
          y++
        ) {
          if (ring > 0 &&
              (x - centerCellX).abs() != ring &&
              (y - centerCellY).abs() != ring) {
            continue;
          }
          for (final target in _cells[(x, y)] ?? const <SnapTarget>[]) {
            add(target);
          }
        }
      }
    }
    for (final target in _large) {
      add(target);
    }
    return found;
  }
}
