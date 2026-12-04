import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/snapping/snap_engine.dart';

const canvas = SnapRect(0, 0, 500, 400);
const engine = SnapEngine();

SnapSession session(
  List<SnapTarget> targets, {
  double zoom = 1,
  SnapOptions options = const SnapOptions(),
  Set<String> selectedIds = const {},
}) => engine.begin(
  canvas: canvas,
  targets: targets,
  selectedIds: selectedIds,
  zoom: zoom,
  options: options,
);

void main() {
  test('canvas center and edges snap on independent axes', () {
    final snap = session([]);
    final center = snap.move(const SnapRect(195, 151, 100, 100));
    expect(center.bounds.left, 200);
    expect(center.bounds.top, 150);
    expect(center.snappedX, isTrue);
    expect(center.snappedY, isTrue);
    expect(center.guides, hasLength(2));

    snap.clear();
    final edge = snap.move(const SnapRect(397, 216, 100, 100));
    expect(edge.bounds.left, 400);
    expect(edge.bounds.top, 216);
    expect(edge.snappedX, isTrue);
    expect(edge.snappedY, isFalse);
  });

  test('object anchors include opposite edges and exact corners', () {
    final snap = session([
      const SnapTarget(id: 'other', bounds: SnapRect(120, 80, 80, 70)),
    ], options: const SnapOptions(canvas: false, equalSpacing: false));
    final result = snap.move(const SnapRect(44, 24, 72, 52));
    expect(result.bounds.right, 120);
    expect(result.bounds.bottom, 80);
    expect(result.snappedX, isTrue);
    expect(result.snappedY, isTrue);
  });

  test('alignment guide spans distant elements and ignores hidden/self', () {
    final snap = session(
      [
        const SnapTarget(id: 'selected', bounds: SnapRect(99, 50, 50, 50)),
        const SnapTarget(id: 'far', bounds: SnapRect(100, 300, 50, 50)),
        const SnapTarget(
          id: 'hidden',
          bounds: SnapRect(101, 20, 50, 50),
          visible: false,
        ),
      ],
      selectedIds: {'selected'},
      options: const SnapOptions(canvas: false, equalSpacing: false),
    );
    final result = snap.move(const SnapRect(104, 100, 50, 50));
    expect(result.bounds.left, 100);
    expect(result.metrics.targetsExamined, 1);
    final guide = result.guides.singleWhere(
      (guide) => guide.axis == SnapAxis.x,
    );
    expect(guide.from.$2, 100);
    expect(guide.to.$2, 350);
  });

  test(
    'smart guide extent and locked targets are independently configurable',
    () {
      final targets = [
        const SnapTarget(id: 'one', bounds: SnapRect(100, 100, 40, 40)),
        const SnapTarget(id: 'two', bounds: SnapRect(100, 300, 40, 40)),
        const SnapTarget(
          id: 'locked',
          bounds: SnapRect(200, 100, 40, 40),
          locked: true,
        ),
      ];
      final normal = session(
        targets,
        options: const SnapOptions(canvas: false, equalSpacing: false),
      );
      final full = normal.move(const SnapRect(103, 180, 40, 40));
      expect(full.guides.singleWhere((g) => g.axis == SnapAxis.x).to.$2, 340);

      final limited = session(
        targets,
        options: const SnapOptions(
          canvas: false,
          equalSpacing: false,
          smartAlignment: false,
          lockedTargets: false,
        ),
      );
      final short = limited.move(const SnapRect(103, 180, 40, 40));
      final fullGuide = full.guides.singleWhere((g) => g.axis == SnapAxis.x);
      final shortGuide = short.guides.singleWhere((g) => g.axis == SnapAxis.x);
      expect(
        shortGuide.to.$2 - shortGuide.from.$2,
        lessThan(fullGuide.to.$2 - fullGuide.from.$2),
      );
      expect(short.metrics.targetsExamined, 2);
    },
  );

  test('equal horizontal spacing continues a row', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(20, 100, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(84, 100, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(151, 101, 40, 40));
    expect(result.bounds.left, 148);
    expect(result.bounds.top, 100);
    expect(
      result.guides.where((g) => g.kind == SnapGuideKind.spacing),
      hasLength(2),
    );
    expect(result.guides.where((g) => g.label == '24'), hasLength(2));
  });

  test('a third fixed object extends the same spacing pattern', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(20, 100, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(84, 100, 40, 40)),
      const SnapTarget(id: 'c', bounds: SnapRect(148, 100, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(215, 101, 40, 40));
    expect(result.bounds.left, 212);
    expect(result.bounds.top, 100);
    expect(result.guides.any((guide) => guide.label == '24'), isTrue);
  });

  test('equal spacing detects an object inserted between two', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(20, 100, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(164, 100, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(96, 100, 40, 40));
    expect(result.bounds.left, 92);
    expect(
      result.guides.where((g) => g.kind == SnapGuideKind.spacing),
      hasLength(2),
    );
    expect(result.guides.where((g) => g.label == '32'), hasLength(2));
  });

  test('center between aligned objects is distinct from equal edge gaps', () {
    final horizontal = session([
      const SnapTarget(id: 'a', bounds: SnapRect(20, 100, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(180, 100, 60, 40)),
    ], options: const SnapOptions(canvas: false));
    final between = horizontal.move(const SnapRect(108, 100, 40, 40));
    expect(between.bounds.centerX, 125);
    expect(
      between.guides.any(
        (g) => g.kind == SnapGuideKind.midpoint && g.label == 'Centro',
      ),
      isTrue,
    );

    final vertical = session([
      const SnapTarget(id: 'a', bounds: SnapRect(100, 20, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(100, 180, 40, 60)),
    ], options: const SnapOptions(canvas: false));
    final upright = vertical.move(const SnapRect(100, 108, 40, 40));
    expect(upright.bounds.centerY, 125);
    expect(
      upright.guides.any(
        (g) => g.kind == SnapGuideKind.midpoint && g.axis == SnapAxis.y,
      ),
      isTrue,
    );
  });

  test('center can align on both axes when the right column only overlaps', () {
    final snap = session([
      const SnapTarget(id: 'upper-left', bounds: SnapRect(57, 47, 109, 72)),
      const SnapTarget(id: 'upper-right', bounds: SnapRect(570, 55, 102, 79)),
      const SnapTarget(id: 'lower-right', bounds: SnapRect(510, 406, 93, 65)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(295, 200, 142, 134));
    expect(result.snappedX, isTrue);
    expect(result.snappedY, isTrue);
    expect(result.bounds.centerX, closeTo(366.25, .001));
    expect(result.bounds.centerY, closeTo(266.5, .001));
    expect(
      result.guides.where((g) => g.kind == SnapGuideKind.midpoint),
      hasLength(2),
    );
  });

  test('equal edge gaps keep their numeric guide over midpoint guide', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(20, 100, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(164, 100, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(96, 100, 40, 40));
    expect(result.guides.any((g) => g.kind == SnapGuideKind.spacing), isTrue);
    expect(result.guides.any((g) => g.kind == SnapGuideKind.midpoint), isFalse);
  });

  test('diagonal snap projects onto both 45-degree directions', () {
    final snap = session([
      const SnapTarget(id: 'anchor', bounds: SnapRect(100, 100, 40, 40)),
    ], options: const SnapOptions(canvas: false, equalSpacing: false));
    final down = snap.move(const SnapRect(178, 176, 40, 40));
    expect(down.bounds.centerX, closeTo(197, .0001));
    expect(down.bounds.centerY, closeTo(197, .0001));
    expect(down.snappedX && down.snappedY, isTrue);
    expect(down.guides.single.kind, SnapGuideKind.diagonal);
    expect(down.guides.single.from, (120, 120));
    snap.clear();
    final up = snap.move(const SnapRect(178, 24, 40, 40));
    expect(up.bounds.centerX, closeTo(197, .0001));
    expect(up.bounds.centerY, closeTo(43, .0001));
    expect(up.guides.single.axis, SnapAxis.diagonal);
  });

  test('diagonal threshold respects zoom, toggle and axis priority', () {
    const target = SnapTarget(id: 'anchor', bounds: SnapRect(100, 100, 20, 20));
    final near = session([target], options: const SnapOptions(canvas: false));
    expect(
      near.move(const SnapRect(145, 139, 10, 10)).guides.single.kind,
      SnapGuideKind.diagonal,
    );
    final zoomed = session(
      [target],
      zoom: 4,
      options: const SnapOptions(canvas: false),
    );
    expect(zoomed.move(const SnapRect(145, 139, 10, 10)).guides, isEmpty);
    final disabled = session([
      target,
    ], options: const SnapOptions(canvas: false, diagonalAlignment: false));
    expect(disabled.move(const SnapRect(145, 139, 10, 10)).guides, isEmpty);

    final axisWins = session([
      const SnapTarget(id: 'axis', bounds: SnapRect(130, 300, 40, 40)),
      const SnapTarget(id: 'diagonal', bounds: SnapRect(200, 200, 40, 40)),
    ], options: const SnapOptions(canvas: false, equalSpacing: false));
    final result = axisWins.move(const SnapRect(133, 133, 40, 40));
    expect(result.bounds.left, 130);
    expect(result.guides.any((g) => g.kind == SnapGuideKind.diagonal), isFalse);
  });

  test('diagonal hysteresis holds then releases cleanly', () {
    final snap = session([
      const SnapTarget(id: 'anchor', bounds: SnapRect(100, 100, 40, 40)),
    ], options: const SnapOptions(canvas: false, equalSpacing: false));
    expect(
      snap.move(const SnapRect(170, 168, 40, 40)).guides.single.kind,
      SnapGuideKind.diagonal,
    );
    expect(
      snap.move(const SnapRect(170, 159, 40, 40)).guides.single.kind,
      SnapGuideKind.diagonal,
    );
    expect(snap.move(const SnapRect(170, 154, 40, 40)).guides, isEmpty);
  });

  test('a third figure continues an arbitrary diagonal at equal distance', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(60, 60, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(130, 110, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(203, 157, 40, 40));
    expect(result.bounds.centerX, 220);
    expect(result.bounds.centerY, 180);
    expect(result.guides.single.kind, SnapGuideKind.diagonalSpacing);
    expect(result.guides.single.from, (80, 80));
    expect(result.guides.single.to, (220, 180));
    expect(result.guides.single.label, '86.0');
  });

  test('a figure centers between two objects on an arbitrary diagonal', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(60, 60, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(130, 110, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(98, 83, 40, 40));
    expect(result.bounds.centerX, 115);
    expect(result.bounds.centerY, 105);
    expect(result.guides.single.kind, SnapGuideKind.midpoint);
    expect(result.guides.single.axis, SnapAxis.diagonal);
    expect(result.guides.single.label, 'Centro');
  });

  test('vertical spacing and column alignment can snap together', () {
    final snap = session([
      const SnapTarget(id: 'a', bounds: SnapRect(120, 20, 40, 40)),
      const SnapTarget(id: 'b', bounds: SnapRect(120, 84, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(123, 151, 40, 40));
    expect(result.bounds.left, 120);
    expect(result.bounds.top, 148);
    expect(
      result.guides.any(
        (g) => g.axis == SnapAxis.x && g.kind == SnapGuideKind.alignment,
      ),
      isTrue,
    );
    expect(
      result.guides.where(
        (g) => g.axis == SnapAxis.y && g.kind == SnapGuideKind.spacing,
      ),
      hasLength(2),
    );
  });

  test('resize matches width without forcing height', () {
    final snap = session([
      const SnapTarget(id: 'other', bounds: SnapRect(300, 30, 120, 80)),
    ], options: const SnapOptions(canvas: false, equalSpacing: false));
    final result = snap.resize(
      const SnapRect(50, 200, 117, 53),
      edges: const SnapResizeEdges(right: true),
    );
    expect(result.bounds.width, 120);
    expect(result.bounds.height, 53);
    expect(result.guides.single.kind, SnapGuideKind.size);
    expect(result.guides.single.label, '120');
  });

  test('resize supports opposite edge and independent height matching', () {
    final snap = session([
      const SnapTarget(id: 'other', bounds: SnapRect(100, 80, 60, 92)),
    ], options: const SnapOptions(canvas: false, equalSpacing: false));
    final result = snap.resize(
      const SnapRect(200, 220, 63, 89),
      edges: const SnapResizeEdges(left: true, top: true),
    );
    expect(result.bounds.width, 60);
    expect(result.bounds.height, 92);
    expect(result.bounds.right, 263);
    expect(result.bounds.bottom, 309);
  });

  test('rotation snaps to 45-degree steps with screen-space hysteresis', () {
    final snap = session([]);
    const bounds = SnapRect(100, 100, 100, 100);
    final initial = snap.rotate(
      43 * math.pi / 180,
      sourceBounds: bounds,
      leverArmPx: 100,
    );
    expect(initial.snapped, isTrue);
    expect(initial.angleRadians, closeTo(math.pi / 4, .0001));
    expect(initial.label, '45°');
    final sticky = snap.rotate(
      40 * math.pi / 180,
      sourceBounds: bounds,
      leverArmPx: 100,
    );
    expect(sticky.angleRadians, closeTo(math.pi / 4, .0001));
    final released = snap.rotate(
      37 * math.pi / 180,
      sourceBounds: bounds,
      leverArmPx: 100,
    );
    expect(released.snapped, isFalse);
    final free = snap.rotate(
      44 * math.pi / 180,
      sourceBounds: bounds,
      leverArmPx: 100,
      bypass: true,
    );
    expect(free.snapped, isFalse);
  });

  test('rotation matches a nearby object and respects lever arm', () {
    final snap = session([
      SnapTarget(
        id: 'other',
        bounds: const SnapRect(230, 100, 60, 60),
        angleRadians: 17 * math.pi / 180,
      ),
    ], options: const SnapOptions(canvas: false));
    const bounds = SnapRect(100, 100, 100, 100);
    final matched = snap.rotate(
      19 * math.pi / 180,
      sourceBounds: bounds,
      leverArmPx: 100,
    );
    expect(matched.angleRadians, closeTo(17 * math.pi / 180, .0001));
    snap.clear();
    final precise = snap.rotate(
      19 * math.pi / 180,
      sourceBounds: bounds,
      leverArmPx: 400,
    );
    expect(precise.snapped, isFalse);
  });

  test('local width and height match rotated targets independently', () {
    final snap = session([
      const SnapTarget(
        id: 'rotated',
        bounds: SnapRect(200, 100, 140, 140),
        angleRadians: math.pi / 4,
        localSize: SnapSize(100, 80),
      ),
    ]);
    final matched = snap.matchSize(
      103,
      78,
      sourceBounds: const SnapRect(100, 100, 140, 140),
      changeWidth: true,
      changeHeight: true,
    );
    expect(matched.width, 100);
    expect(matched.height, 80);
    expect(matched.snappedWidth && matched.snappedHeight, isTrue);
    final widthOnly = snap.matchSize(
      103,
      78,
      sourceBounds: const SnapRect(100, 100, 140, 140),
      changeWidth: true,
      changeHeight: false,
    );
    expect(widthOnly.width, 100);
    expect(widthOnly.height, 78);
    final bypassed = snap.matchSize(
      103,
      78,
      sourceBounds: const SnapRect(100, 100, 140, 140),
      changeWidth: true,
      changeHeight: true,
      bypass: true,
    );
    expect(bypassed.snappedWidth || bypassed.snappedHeight, isFalse);
  });

  test('corner radius matches another corner with hysteresis', () {
    final snap = session([]);
    const bounds = SnapRect(100, 100, 100, 100);
    const own = SnapCornerRadii(
      topLeft: 12,
      topRight: 24,
      bottomRight: 30,
      bottomLeft: 40,
    );
    final matched = snap.cornerRadius(
      22,
      corner: SnapCorner.topLeft,
      sourceBounds: bounds,
      ownRadii: own,
    );
    expect(matched.radius, 24);
    expect(matched.match, SnapRadiusMatch.sameShape);
    final sticky = snap.cornerRadius(
      32,
      corner: SnapCorner.topLeft,
      sourceBounds: bounds,
      ownRadii: own,
    );
    expect(sticky.radius, 24);
    snap.clear();
    final free = snap.cornerRadius(
      22,
      corner: SnapCorner.topLeft,
      sourceBounds: bounds,
      ownRadii: own,
      bypass: true,
    );
    expect(free.radius, 22);
  });

  test('corner radius matches a nearby object and screen-space threshold', () {
    const target = SnapTarget(
      id: 'other',
      bounds: SnapRect(300, 100, 60, 60),
      cornerRadii: SnapCornerRadii.all(18),
    );
    const own = SnapCornerRadii.all(4);
    const bounds = SnapRect(100, 100, 100, 100);
    final normal = session([target]);
    final matched = normal.cornerRadius(
      20,
      corner: SnapCorner.topLeft,
      sourceBounds: bounds,
      ownRadii: own,
    );
    expect(matched.radius, 18);
    expect(matched.match, SnapRadiusMatch.otherShape);
    final zoomed = session([target], zoom: 4);
    final unsnapped = zoomed.cornerRadius(
      20,
      corner: SnapCorner.topLeft,
      sourceBounds: bounds,
      ownRadii: own,
    );
    expect(unsnapped.snapped, isFalse);
  });

  test('concentric rounded corners match curvature centers', () {
    final snap = session([
      const SnapTarget(
        id: 'outer',
        bounds: SnapRect(0, 0, 200, 200),
        cornerRadii: SnapCornerRadii.all(40),
      ),
    ]);
    const own = SnapCornerRadii.all(12);
    final matched = snap.cornerRadius(
      29,
      corner: SnapCorner.topLeft,
      sourceBounds: const SnapRect(10, 10, 180, 180),
      ownRadii: own,
    );
    expect(matched.radius, 30);
    expect(matched.match, SnapRadiusMatch.concentric);
    snap.clear();
    final offset = snap.cornerRadius(
      25,
      corner: SnapCorner.topLeft,
      sourceBounds: const SnapRect(10, 20, 180, 180),
      ownRadii: own,
    );
    expect(offset.snapped, isFalse);
  });

  test('rotated targets do not offer false concentric corner matches', () {
    final snap = session([
      const SnapTarget(
        id: 'rotated',
        bounds: SnapRect(0, 0, 200, 200),
        angleRadians: math.pi / 4,
        cornerRadii: SnapCornerRadii.all(40),
      ),
    ]);
    final result = snap.cornerRadius(
      29,
      corner: SnapCorner.topLeft,
      sourceBounds: const SnapRect(10, 10, 180, 180),
      ownRadii: const SnapCornerRadii.all(12),
    );
    expect(result.snapped, isFalse);
  });

  test(
    'selected ids form one bounding box and internal nodes do not target',
    () {
      final jointBounds = SnapRect.enclosing(const [
        SnapRect(94, 90, 40, 40),
        SnapRect(144, 90, 50, 40),
      ]);
      expect(jointBounds.left, 94);
      expect(jointBounds.width, 100);
      final snap = session(
        [
          const SnapTarget(id: 'a', bounds: SnapRect(20, 20, 40, 40)),
          const SnapTarget(id: 'b', bounds: SnapRect(70, 20, 40, 40)),
          const SnapTarget(id: 'other', bounds: SnapRect(200, 90, 40, 40)),
        ],
        selectedIds: {'a', 'b'},
        options: const SnapOptions(canvas: false, equalSpacing: false),
      );
      final result = snap.move(jointBounds);
      expect(result.bounds.right, 200);
      expect(result.metrics.targetsExamined, 1);
    },
  );

  test('threshold is in screen pixels at different zoom levels', () {
    for (final zoom in [.25, 1.0, 4.0]) {
      final snap = session([], zoom: zoom);
      final within = snap.move(SnapRect(5 / zoom, 150, 100, 100));
      expect(within.bounds.left, 0);
      snap.clear();
      final outside = snap.move(SnapRect(7 / zoom, 150, 100, 100));
      expect(outside.bounds.left, 7 / zoom);
    }
  });

  test('hysteresis holds a candidate then releases and bypass clears it', () {
    final snap = session([]);
    expect(snap.move(const SnapRect(4, 70, 40, 40)).bounds.left, 0);
    expect(snap.move(const SnapRect(8, 70, 40, 40)).bounds.left, 0);
    expect(snap.move(const SnapRect(11, 70, 40, 40)).bounds.left, 11);
    expect(
      snap.move(const SnapRect(4, 70, 40, 40), bypass: true).bounds.left,
      4,
    );
  });

  test('spatial lookup caps targets examined in a large scene', () {
    final targets = [
      for (var i = 0; i < 2000; i++)
        SnapTarget(
          id: '$i',
          bounds: SnapRect((i % 100) * 1000, (i ~/ 100) * 1000, 30, 30),
        ),
    ];
    final snap = session(targets);
    final result = snap.move(const SnapRect(2004, 2000, 30, 30));
    expect(result.metrics.targetsExamined, lessThan(20));
  });

  test('distant objects are not snap targets even with matching x', () {
    final snap = session([
      const SnapTarget(id: 'distant', bounds: SnapRect(100, 2000, 40, 40)),
    ], options: const SnapOptions(canvas: false));
    final result = snap.move(const SnapRect(103, 100, 40, 40));
    expect(result.bounds.left, 103);
    expect(result.metrics.targetsExamined, 0);
  });
}
