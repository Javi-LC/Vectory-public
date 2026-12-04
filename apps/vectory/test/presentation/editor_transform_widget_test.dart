import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/transform_handle.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/selection_geometry.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final (name, screenSize) in [
    ('desktop', const Size(1200, 900)),
    ('mobile', const Size(393, 852)),
  ]) {
    testWidgets('real $name handles resize and edit one corner radius', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = screenSize;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final controller = EditorController(initialDocument: _document());
      addTearDown(controller.dispose);
      controller.selectNode('shape');
      await tester.pumpWidget(VectoryApp(controller: controller));

      final viewport = find.byKey(const Key('editor-viewport'));
      CustomPaint canvas() => tester.widget<CustomPaint>(
        find.descendant(of: viewport, matching: find.byType(CustomPaint)),
      );
      SelectionOverlayPainter overlay() =>
          canvas().foregroundPainter! as SelectionOverlayPainter;
      Offset handlePosition(TransformHandle handle) {
        final geometry = (canvas().painter! as DocumentPainter).geometry;
        final node = controller.selectedNode!;
        final point = selectionHandles(
          node,
          geometry.scale,
        ).singleWhere((entry) => entry.handle == handle).position;
        return tester.getTopLeft(viewport) +
            geometry.offset +
            Offset(point.x * geometry.scale, point.y * geometry.scale);
      }

      final right = await tester.startGesture(
        handlePosition(TransformHandle.right),
      );
      await right.moveBy(const Offset(20, 0));
      await tester.pump();
      await right.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(controller.isDragging, isTrue);
      expect(controller.selectedNode!.size.width, greaterThan(180));
      expect(controller.document.revision, 0);
      await right.up();
      await tester.pump();
      expect(controller.document.revision, 1);

      final originalRadii =
          (controller.selectedNode! as RectangleNode).cornerRadii;
      const radiusHandle = TransformHandle.radiusTopLeft;
      final radiusPosition = handlePosition(radiusHandle);
      final radius = await tester.createGesture(
        kind: name == 'desktop'
            ? PointerDeviceKind.mouse
            : PointerDeviceKind.touch,
      );
      if (name == 'desktop') {
        await radius.addPointer(location: Offset.zero);
        await radius.moveTo(radiusPosition);
        await tester.pump();
        expect(overlay().hoveredRadiusHandle, radiusHandle);
        await radius.moveTo(Offset.zero);
        await tester.pump();
        expect(overlay().hoveredRadiusHandle, isNull);
      }
      await radius.down(radiusPosition);
      await radius.moveBy(const Offset(20, 20));
      await tester.pump();
      expect(overlay().activeHandle, radiusHandle);
      expect(overlay().activeCorner, NodeCorner.topLeft);
      await radius.moveBy(const Offset(20, 20));
      await tester.pump();
      final editedRadii =
          (controller.selectedNode! as RectangleNode).cornerRadii;
      expect(editedRadii.topLeft, greaterThan(originalRadii.topLeft));
      expect(editedRadii.topRight, originalRadii.topRight);
      await radius.up();
      await radius.removePointer();
      await tester.pump();
      expect(overlay().activeHandle, isNull);
      expect(controller.document.revision, 2);
      controller.undo();
      expect(
        (controller.selectedNode! as RectangleNode).cornerRadii,
        originalRadii,
      );
    });
  }

  testWidgets('rotation handle rotates the painted selection on desktop', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);
    controller.selectNode('shape');
    await tester.pumpWidget(VectoryApp(controller: controller));

    final viewport = find.byKey(const Key('editor-viewport'));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: viewport,
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as DocumentPainter;
    final geometry = painter.geometry;
    final node = controller.selectedNode!;
    final handle = selectionHandles(
      node,
      geometry.scale,
    ).singleWhere((entry) => entry.handle == TransformHandle.rotate).position;
    Offset onScreen(Vec2 point) =>
        tester.getTopLeft(viewport) +
        geometry.offset +
        Offset(point.x * geometry.scale, point.y * geometry.scale);
    final gesture = await tester.startGesture(onScreen(handle));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    final target =
        node.center +
        rotateOffset(
          Vec2(0, -node.size.height / 2 - 28 / geometry.scale),
          math.pi / 4,
        );
    await gesture.moveTo(onScreen(target));
    await tester.pump();
    expect(
      controller.selectedNode!.rotationRadians,
      closeTo(math.pi / 4, .001),
    );
    expect(controller.document.revision, 0);
    await gesture.up();
    await tester.pump();
    expect(controller.document.revision, 1);
    expect(
      controller.selectedNode!.rotationRadians,
      closeTo(math.pi / 4, .001),
    );
  });
}

VectoryDocument _document() => VectoryDocument(
  id: 'transform-widget-test',
  revision: 0,
  artboards: [
    Artboard(
      id: 'artboard',
      name: 'Prueba',
      size: const Size2(500, 400),
      background: const ArgbColor(0xffffffff),
      nodes: const [
        RectangleNode(
          id: 'shape',
          name: 'Forma',
          position: Vec2(80, 70),
          size: Size2(180, 160),
          fill: ArgbColor(0xff2988e5),
          cornerRadii: CornerRadii.all(8),
        ),
      ],
    ),
  ],
);
