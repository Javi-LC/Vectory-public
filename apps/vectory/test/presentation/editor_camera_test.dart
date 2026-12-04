import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/editor_camera.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  test('initial fitting happens once; zoom preserves its pointer anchor', () {
    final camera = EditorCamera();
    addTearDown(camera.dispose);
    camera.initialize(
      const Rect.fromLTWH(288, 0, 600, 700),
      const Size2(800, 600),
    );
    final before = camera.geometry;
    camera.initialize(
      const Rect.fromLTWH(0, 0, 1200, 700),
      const Size2(800, 600),
    );
    expect(camera.geometry, before);
    const anchor = Offset(450, 200);
    final documentPoint = camera.geometry.toDocument(anchor);
    camera.zoomTo(2, anchor);
    expect(
      camera.geometry.toDocument(anchor).x,
      closeTo(documentPoint.x, 1e-8),
    );
    expect(
      camera.geometry.toDocument(anchor).y,
      closeTo(documentPoint.y, 1e-8),
    );
    camera.pan(const Offset(23, -17));
    final afterPan = camera.geometry;
    camera.initialize(
      const Rect.fromLTWH(0, 0, 400, 700),
      const Size2(800, 600),
    );
    expect(camera.geometry, afterPan);
  });

  testWidgets('panels, layer resize and breakpoints never move the camera', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
    });
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.tap(find.byKey(const Key('zoom-in')));
    await tester.pumpAndSettle();
    final before = _painter(tester).geometry;
    final origin = tester.getTopLeft(find.byKey(const Key('editor-viewport')));
    for (final key in [
      'desktop-tool-move',
      'layers-button',
      'desktop-tool-move',
      'layers-button',
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pump(const Duration(milliseconds: 80));
      expect(_painter(tester).geometry, before);
      expect(
        tester.getTopLeft(find.byKey(const Key('editor-viewport'))),
        origin,
      );
      await tester.pumpAndSettle();
      expect(_painter(tester).geometry, before);
    }
    await tester.drag(
      find.byKey(const Key('layers-resize-handle')),
      const Offset(32, 0),
    );
    await tester.pumpAndSettle();
    expect(_painter(tester).geometry, before);
    tester.view.physicalSize = const Size(700, 900);
    await tester.pumpAndSettle();
    expect(_painter(tester).geometry, before);
    expect(tester.getTopLeft(find.byKey(const Key('editor-viewport'))), origin);
    tester.view.physicalSize = const Size(1400, 900);
    await tester.pumpAndSettle();
    expect(_painter(tester).geometry, before);
    expect(controller.document.revision, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ctrl wheel zooms at the pointer and ordinary wheel pans', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
    });
    final controller = EditorController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    const pointer = Offset(650, 280);
    final origin = tester.getTopLeft(find.byKey(const Key('editor-viewport')));
    final local = pointer - origin;
    final before = _painter(tester).geometry;
    final point = before.toDocument(local);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(
      const PointerScrollEvent(position: pointer, scrollDelta: Offset(0, -100)),
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    final zoomed = _painter(tester).geometry;
    expect(zoomed.scale, greaterThan(before.scale));
    expect(zoomed.toDocument(local).x, closeTo(point.x, .00001));
    await tester.sendEventToBinding(
      const PointerScrollEvent(position: pointer, scrollDelta: Offset(15, 30)),
    );
    await tester.pump();
    expect(
      _painter(tester).geometry.offset,
      zoomed.offset - const Offset(15, 30),
    );
    expect(controller.document.revision, 0);
  });
}

DocumentPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byKey(const Key('editor-viewport')),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as DocumentPainter;
