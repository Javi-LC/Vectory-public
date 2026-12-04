import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/vectory_app.dart';
import 'package:vectory/src/presentation/editor_panel_controls.dart';
import 'package:vectory/src/presentation/editor_menu.dart';
import 'package:vectory/src/presentation/editor_text_controls.dart';

void main() {
  for (final width in [1200.0, 393.0]) {
    testWidgets('contextual text controls edit the selection at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = EditorController()..selectNode('text-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();

      final bar = find.byType(EditorCanvasTextBar);
      expect(bar, findsOneWidget);
      final bounds = tester.getRect(bar);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(width));
      await tester.tap(
        find.descendant(of: bar, matching: find.byTooltip('Subrayar')),
      );
      await tester.pumpAndSettle();
      expect((controller.selectedNode as TextNode).format!.underline, isTrue);

      await tester.tap(
        find.descendant(of: bar, matching: find.byTooltip('Estilos de texto')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cuerpo').last);
      await tester.pumpAndSettle();
      final text = controller.selectedNode! as TextNode;
      expect(text.fontSize, 20);
      expect(text.format!.weight, 400);
      expect(text.format!.underline, isTrue);
      controller.undo();
      await tester.pumpAndSettle();
      expect((controller.selectedNode as TextNode).fontSize, 52);
      expect((controller.selectedNode as TextNode).format!.underline, isTrue);

      if (width < 900) {
        await tester.tap(
          find.descendant(
            of: bar,
            matching: find.byTooltip('Tamaño del texto'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('32 px'));
        await tester.pumpAndSettle();
        expect((controller.selectedNode as TextNode).fontSize, 32);
      }

      await _openTextInspector(tester, width);
      final center = find.byTooltip('Centrar texto');
      await tester.ensureVisible(center);
      await tester.tap(center);
      await tester.pumpAndSettle();
      expect(
        (controller.selectedNode as TextNode).format!.alignment,
        TextBlockAlignment.center,
      );

      controller.selectNode('shape-1');
      await tester.pumpAndSettle();
      expect(bar, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('edits multiline text through the inspector at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = EditorController()..selectNode('text-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      await _openTextInspector(tester, width);

      final content = find.descendant(
        of: find.byKey(const PageStorageKey('inspector-text-field')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(content);
      await tester.enterText(content, 'Título\nSubtítulo');
      expect(
        tester.widget<TextField>(content).textInputAction,
        TextInputAction.newline,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final node = controller.selectedNode as TextNode;
      expect(node.text, 'Título\nSubtítulo');
      expect(node.format, const TextBlockFormat());

      final settings = find.text('Formato y caja');
      await tester.ensureVisible(settings);
      final triggerLeft = tester.getTopLeft(settings).dx;
      await tester.tap(settings);
      await tester.pumpAndSettle();
      final header = find.widgetWithText(EditorPanelHeader, 'Formato y caja');
      expect(header, findsOneWidget);
      final center = tester.getCenter(header);
      if (width >= 900) {
        expect(center.dx, lessThan(triggerLeft));
      } else {
        expect(center.dx, closeTo(width / 2, .5));
      }
      final underline = find.byTooltip('Subrayado');
      await tester.ensureVisible(underline);
      await tester.tap(underline);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(EditorMenuItem<bool>, 'Sí'));
      await tester.pumpAndSettle();
      expect((controller.selectedNode as TextNode).format!.underline, isTrue);

      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.selectedNode, node);
      await tester.tap(find.byTooltip('Cerrar panel de texto'));
      await tester.pumpAndSettle();
      expect(header, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('search panel replaces text across editable layers', (
    tester,
  ) async {
    final controller = EditorController()..selectNode('text-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();
    await _openTextInspector(
      tester,
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
    );

    final searchButton = find.byTooltip('Buscar y transformar');
    await tester.ensureVisible(searchButton);
    await tester.tap(searchButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Buscar en'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capas editables'));
    await tester.pumpAndSettle();
    Finder field(String label) => find.descendant(
      of: find.byKey(ValueKey(label)),
      matching: find.byType(TextField),
    );
    await tester.enterText(field('Buscar'), 'Vectory');
    await tester.pumpAndSettle();
    expect(find.text('1 coincidencia'), findsOneWidget);
    await tester.enterText(field('Reemplazar por'), 'Cartel');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reemplazar todo'));
    await tester.pumpAndSettle();
    expect((controller.selectedNode as TextNode).text, 'Cartel');
    expect(find.text('0 coincidencias'), findsOneWidget);
  });
}

Future<void> _openTextInspector(WidgetTester tester, double width) async {
  final tool = width >= 900 ? 'desktop-tool-text' : 'mobile-tool-text';
  await tester.tap(find.byKey(Key(tool)));
  await tester.pumpAndSettle();
}
