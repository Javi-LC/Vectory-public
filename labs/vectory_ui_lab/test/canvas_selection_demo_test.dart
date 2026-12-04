import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory_ui_lab/canvas_selection_demo.dart';

void main() {
  Future<void> pumpDemo(WidgetTester tester, {bool rounded = true}) async {
    await tester.binding.setSurfaceSize(const Size(700, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CanvasSelectionDemo(supportsCornerRadius: rounded),
        ),
      ),
    );
  }

  testWidgets('shows separate rotate, eight resize and four radius handles', (
    tester,
  ) async {
    await pumpDemo(tester);
    expect(find.byKey(const ValueKey('canvas-rotate-handle')), findsOneWidget);
    for (final position in [
      'top-left',
      'top',
      'top-right',
      'right',
      'bottom-right',
      'bottom',
      'bottom-left',
      'left',
    ]) {
      expect(find.byKey(ValueKey('canvas-resize-$position')), findsOneWidget);
    }
    for (final corner in ['topLeft', 'topRight', 'bottomLeft', 'bottomRight']) {
      expect(find.byKey(ValueKey('canvas-radius-$corner')), findsOneWidget);
    }
    expect(
      tester.getCenter(find.byKey(const ValueKey('canvas-rotate-handle'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('canvas-bounds'))).dy,
      ),
    );
  });

  testWidgets('edge resize changes only one dimension; corner changes both', (
    tester,
  ) async {
    await pumpDemo(tester);
    final bounds = find.byKey(const ValueKey('canvas-bounds'));
    final initial = tester.getSize(bounds);
    await tester.drag(
      find.byKey(const ValueKey('canvas-resize-right')),
      const Offset(34, 0),
    );
    await tester.pump();
    final edgeResized = tester.getSize(bounds);
    expect(edgeResized.width, greaterThan(initial.width));
    expect(edgeResized.height, initial.height);
    await tester.drag(
      find.byKey(const ValueKey('canvas-resize-bottom-right')),
      const Offset(24, 20),
    );
    await tester.pump();
    final cornerResized = tester.getSize(bounds);
    expect(cornerResized.width, greaterThan(edgeResized.width));
    expect(cornerResized.height, greaterThan(edgeResized.height));
  });

  testWidgets('edge resize matches a reference width with a temporary guide', (
    tester,
  ) async {
    await pumpDemo(tester);
    final handle = find.byKey(const ValueKey('canvas-resize-right'));
    final bounds = find.byKey(const ValueKey('canvas-bounds'));
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-118, 0));
    await tester.pump();
    expect(tester.getSize(bounds).width, closeTo(88, .1));
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsNothing);
  });

  testWidgets('radius controls are inside and move independently', (
    tester,
  ) async {
    await pumpDemo(tester);
    final topLeft = find.byKey(const ValueKey('canvas-radius-topLeft'));
    final topRight = find.byKey(const ValueKey('canvas-radius-topRight'));
    final bounds = tester.getRect(find.byKey(const ValueKey('canvas-bounds')));
    final before = tester.getCenter(topLeft);
    final otherBefore = tester.getCenter(topRight);
    expect(before.dx, greaterThan(bounds.left));
    expect(before.dy, greaterThan(bounds.top));
    await tester.drag(topLeft, const Offset(20, 20));
    await tester.pump();
    expect(tester.getCenter(topLeft).dx, greaterThan(before.dx));
    expect(tester.getCenter(topRight), otherBefore);
  });

  testWidgets('upper handle rotates the selection', (tester) async {
    await pumpDemo(tester);
    final handle = find.byKey(const ValueKey('canvas-rotate-handle'));
    final transform = find.ancestor(
      of: handle,
      matching: find.byType(Transform),
    );
    final before = tester
        .widget<Transform>(transform.first)
        .transform
        .storage[1];
    await tester.drag(handle, const Offset(45, 25));
    await tester.pump();
    final after = tester
        .widget<Transform>(transform.first)
        .transform
        .storage[1];
    expect(after, isNot(before));
  });

  testWidgets('rotation guide appears at 45 degrees and clears on release', (
    tester,
  ) async {
    await pumpDemo(tester);
    final handle = find.byKey(const ValueKey('canvas-rotate-handle'));
    final center = tester.getCenter(
      find.byKey(const ValueKey('canvas-bounds')),
    );
    final lever = center.dy - tester.getCenter(handle).dy;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    await gesture.moveTo(
      center + Offset(lever * .70710678118, -lever * .70710678118),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsOneWidget);
    final transform = find.ancestor(
      of: handle,
      matching: find.byType(Transform),
    );
    expect(
      tester.widget<Transform>(transform.first).transform.storage[1],
      closeTo(.70710678118, .01),
    );
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsNothing);
  });

  testWidgets('rotated width snaps without moving the opposite edge', (
    tester,
  ) async {
    await pumpDemo(tester);
    final bounds = find.byKey(const ValueKey('canvas-bounds'));
    final rotate = find.byKey(const ValueKey('canvas-rotate-handle'));
    final center = tester.getCenter(bounds);
    final lever = center.dy - tester.getCenter(rotate).dy;
    final turn = await tester.startGesture(tester.getCenter(rotate));
    await turn.moveBy(const Offset(0, -20));
    await tester.pump();
    await turn.moveTo(
      center + Offset(lever * .70710678118, -lever * .70710678118),
    );
    await tester.pump();
    await turn.up();
    await tester.pump();

    final widthBefore = tester.getSize(bounds).width;
    final centerBefore = tester.getCenter(bounds);
    final leftBefore =
        centerBefore -
        Offset(widthBefore * .70710678118 / 2, widthBefore * .70710678118 / 2);
    final right = find.byKey(const ValueKey('canvas-resize-right'));
    final resize = await tester.startGesture(tester.getCenter(right));
    await resize.moveBy(const Offset(-14.14213562, -14.14213562));
    await tester.pump();
    await resize.moveBy(const Offset(-83.43860018, -83.43860018));
    await tester.pump();
    final widthAfter = tester.getSize(bounds).width;
    final centerAfter = tester.getCenter(bounds);
    final leftAfter =
        centerAfter -
        Offset(widthAfter * .70710678118 / 2, widthAfter * .70710678118 / 2);
    expect(widthAfter, closeTo(88, .2));
    expect((leftAfter - leftBefore).distance, lessThan(.2));
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsOneWidget);
    await resize.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsNothing);
  });

  testWidgets('corner radius snaps to a sibling then releases cleanly', (
    tester,
  ) async {
    await pumpDemo(tester);
    final handle = find.byKey(const ValueKey('canvas-radius-topLeft'));
    final initial = tester.getCenter(handle);
    final gesture = await tester.startGesture(initial);
    await gesture.moveBy(const Offset(-20, -20));
    await tester.pump();
    await gesture.moveBy(const Offset(18, 18));
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsOneWidget);
    expect(tester.getCenter(handle).dx, closeTo(initial.dx, .1));
    await gesture.moveBy(const Offset(-26, -26));
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsNothing);
    expect(tester.getCenter(handle).dx, lessThan(initial.dx - 10));
    await gesture.up();
  });

  testWidgets('non-rounded shapes omit radius controls', (tester) async {
    await pumpDemo(tester, rounded: false);
    expect(find.byKey(const ValueKey('canvas-radius-topLeft')), findsNothing);
    expect(
      find.byKey(const ValueKey('canvas-resize-top-left')),
      findsOneWidget,
    );
  });

  testWidgets('blank canvas deselects and tapping shape reselects', (
    tester,
  ) async {
    await pumpDemo(tester);
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-bounds')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('canvas-object')));
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-bounds')), findsOneWidget);
  });

  testWidgets('dragging reveals a temporary guide which clears on release', (
    tester,
  ) async {
    await pumpDemo(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('canvas-object'))),
    );
    var foundGuide = false;
    for (var step = 0; step < 24; step++) {
      await gesture.moveBy(const Offset(-2, 0));
      await tester.pump();
      if (find
          .byKey(const ValueKey('canvas-snap-guides'))
          .evaluate()
          .isNotEmpty) {
        foundGuide = true;
        break;
      }
    }
    expect(foundGuide, isTrue);
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('canvas-snap-guides')), findsNothing);
  });

  testWidgets('holding the provisional bypass key keeps a drag free', (
    tester,
  ) async {
    await pumpDemo(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('canvas-object'))),
    );
    for (var step = 0; step < 24; step++) {
      await gesture.moveBy(const Offset(-2, 0));
      await tester.pump();
      expect(find.byKey(const ValueKey('canvas-snap-guides')), findsNothing);
    }
    await gesture.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  });
}
