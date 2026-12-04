import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/glass_material.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('opens and edits a saved glass document at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = EditorController(
        initialDocument: VectoryDocument(
          id: 'glass-document',
          revision: 0,
          artboards: [
            Artboard(
              id: 'artboard',
              name: 'Cristal guardado',
              size: const Size2(240, 180),
              background: const ArgbColor(0xff2090d0),
              nodes: [
                RectangleNode(
                  id: 'glass',
                  name: 'Cristal',
                  position: const Vec2(70, 50),
                  size: const Size2(80, 60),
                  fill: const ArgbColor(0xffffffff),
                  glass: GlassMaterial.clear,
                ),
              ],
            ),
          ],
        ),
      )..selectNode('glass');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((widget) => widget.painter)
          .whereType<DocumentPainter>()
          .single;
      expect(painter.devicePixelRatio, 2);
      final renderer = painter.glassRenderer!;
      expect(renderer.lastError, isNull);
      expect(renderer.bytes, greaterThan(0));
      final original = controller.document;
      controller.nudgeSelected(x: 10, y: 0);
      await tester.pumpAndSettle();
      expect(renderer.lastError, isNull);
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.selectedNode, original.nodeById('glass'));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(renderer.bytes, 0);
    });
  }
}
