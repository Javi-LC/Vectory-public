import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/glass_material.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final width in [1200.0, 393.0]) {
    testWidgets('precision pad captures vertical drag at width $width', (
      tester,
    ) async {
      final controller = await _mount(tester, width);
      final before = controller.selectedNode!.position;
      final pad = find.byKey(const Key('inspector-precision-pad'));
      await tester.ensureVisible(pad);
      final gesture = await tester.startGesture(tester.getCenter(pad));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      await gesture.moveBy(const Offset(10, -30));
      await tester.pump();
      expect(controller.selectedNode!.position.x, before.x);
      expect(controller.selectedNode!.position.y, lessThan(before.y));
      expect(controller.document.revision, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await gesture.up();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(controller.selectedNode!.position, before);
      expect(controller.document.revision, 0);
    });
  }

  testWidgets('crystal addition previews, cancels and commits reversibly', (
    tester,
  ) async {
    final controller = await _mount(tester, 1200);
    await tester.tap(find.byKey(const Key('desktop-tool-style')));
    await tester.pumpAndSettle();
    final add = find.byTooltip('Añadir cristal');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.glass, GlassMaterial.regular);
    expect(controller.document.revision, 0);
    await tester.tap(find.byKey(const Key('glass-cancel')));
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.glass, isNull);

    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('glass-preset-Clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('glass-close')));
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.glass, GlassMaterial.clear);
    expect(controller.document.revision, 1);
    controller.undo();
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.glass, isNull);
  });
}

Future<EditorController> _mount(WidgetTester tester, double width) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final controller = EditorController()..selectNode('shape-1');
  addTearDown(controller.dispose);
  await tester.pumpWidget(VectoryApp(controller: controller));
  return controller;
}
