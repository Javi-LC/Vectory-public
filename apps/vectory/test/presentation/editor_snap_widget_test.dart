import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final (name, screenSize) in [
    ('desktop', const Size(1200, 900)),
    ('mobile', const Size(393, 852)),
  ]) {
    testWidgets(
      'snapping guides follow a real $name drag and clear on release',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = screenSize;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final controller = EditorController(initialDocument: _document());
        addTearDown(controller.dispose);
        await tester.pumpWidget(VectoryApp(controller: controller));

        final viewport = find.byKey(const Key('editor-viewport'));
        SelectionOverlayPainter painter() =>
            tester
                    .widget<CustomPaint>(
                      find.descendant(
                        of: viewport,
                        matching: find.byType(CustomPaint),
                      ),
                    )
                    .foregroundPainter!
                as SelectionOverlayPainter;
        final geometry = painter().geometry;
        final start =
            tester.getTopLeft(viewport) +
            geometry.offset +
            Offset(70 * geometry.scale, 70 * geometry.scale);
        final gesture = await tester.startGesture(start);
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        expect(controller.isDragging, isTrue);
        expect(controller.selectedNodeId, 'moving');
        expect(painter().geometry.scale, closeTo(geometry.scale, .001));
        expect(painter().geometry.offset.dy, closeTo(geometry.offset.dy, .001));

        await gesture.moveBy(
          Offset(258 * geometry.scale - 20, 70 * geometry.scale),
        );
        await tester.pump();
        expect(controller.selectedNode!.position.x, closeTo(310, .001));
        expect(controller.selectedNode!.position.y, closeTo(120, .001));
        expect(controller.document.revision, 0);
        expect(painter().snapGuides, isNotEmpty);

        await gesture.up();
        await tester.pump();
        expect(painter().snapGuides, isEmpty);
        expect(controller.document.revision, 1);
        controller.undo();
        await tester.pump();
        expect(controller.selectedNode!.position, const Vec2(50, 50));
      },
    );
  }
}

VectoryDocument _document() => VectoryDocument(
  id: 'widget-snapping-test',
  revision: 0,
  artboards: [
    Artboard(
      id: 'artboard',
      name: 'Prueba',
      size: const Size2(500, 400),
      background: const ArgbColor(0xffffffff),
      nodes: const [
        RectangleNode(
          id: 'moving',
          name: 'Móvil',
          position: Vec2(50, 50),
          size: Size2(40, 40),
          fill: ArgbColor(0xff2988e5),
        ),
        RectangleNode(
          id: 'target',
          name: 'Referencia',
          position: Vec2(300, 200),
          size: Size2(60, 60),
          fill: ArgbColor(0xff444444),
        ),
      ],
    ),
  ],
);
