import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('border panel, sides, menus, color and undo at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      final before = controller.document;
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          Key('${size.width >= 900 ? 'desktop' : 'mobile'}-tool-style'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('inspector-border-button')),
      );
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      expect(controller.document.revision, before.revision);
      expect(controller.isEditingBorder, isTrue);
      await tester.enterText(find.byKey(const Key('border-width-field')), '3');
      await tester.tap(find.byKey(const Key('border-width-sides')));
      await tester.pumpAndSettle();
      for (final (side, value) in [
        ('top', '5'),
        ('right', '10'),
        ('bottom', '0'),
        ('left', '2'),
      ]) {
        await tester.enterText(find.byKey(Key('border-width-$side')), value);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }
      expect(
        borderOf(controller.selectedNode!)!.widths,
        const BorderWidths(top: 5, right: 10, bottom: 0, left: 2),
      );
      await tester.tap(find.byKey(const Key('border-style-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('border-style-dashed')));
      await tester.pumpAndSettle();
      expect(controller.isEditingBorder, isTrue);
      expect(borderOf(controller.selectedNode!)!.style, BorderLineStyle.dashed);
      await tester.ensureVisible(
        find.byKey(const Key('border-alignment-outside')),
      );
      await tester.tap(find.byKey(const Key('border-alignment-outside')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('border-color-field')));
      await tester.enterText(
        find.byKey(const Key('border-color-field')),
        'FF33AA',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('border-color-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('border-color-button')));
      await tester.pumpAndSettle();
      expect(find.text('Color del borde'), findsOneWidget);
      expect(find.byKey(const Key('color-mode-linear')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('color-value-hex')));
      await tester.enterText(
        find.byKey(const Key('color-value-hex')),
        '80445566',
      );
      await tester.ensureVisible(find.byKey(const Key('color-picker-apply')));
      await tester.tap(find.byKey(const Key('color-picker-apply')));
      await tester.pumpAndSettle();
      expect(controller.isEditingBorder, isTrue);
      expect(
        borderOf(controller.selectedNode!)!.color,
        const ArgbColor(0x80445566),
      );
      await tester.ensureVisible(find.byKey(const Key('border-picker-close')));
      await tester.tap(find.byKey(const Key('border-picker-close')));
      await tester.pumpAndSettle();
      expect(controller.document.revision, before.revision + 1);
      final after = controller.selectedNode;
      expect(borderOf(after!)!.alignment, BorderAlignment.outside);
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('border-width-top')), '99');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('border-picker-cancel')));
      await tester.tap(find.byKey(const Key('border-picker-cancel')));
      await tester.pumpAndSettle();
      expect(controller.selectedNode, after);
      await tester.tap(find.byKey(const Key('inspector-border-remove')));
      await tester.pumpAndSettle();
      expect(borderOf(controller.selectedNode!), isNull);
      controller.undo();
      expect(controller.selectedNode, after);
      controller.undo();
      expect(controller.selectedNode, before.nodeById('shape-1'));
      controller.redo();
      expect(controller.selectedNode, after);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'outside click applies pending width and lets the action continue',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('desktop-tool-style')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('border-width-field')), '12');
      await tester.tap(find.byKey(const Key('layer-text-1')));
      await tester.pumpAndSettle();
      expect(controller.isEditingBorder, isFalse);
      expect(
        borderOf(controller.document.nodeById('shape-1')!)!.widths.top,
        12,
      );
      expect(find.byKey(const Key('border-editor-panel')), findsNothing);
      expect(controller.selectedNodeId, 'text-1');
    },
  );
  testWidgets(
    'new border, nested color cancel and undo shortcuts preserve the transaction',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      final original = controller.document;
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('desktop-tool-style')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.document, same(original));
      expect(controller.canUndo, isFalse);
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('border-width-field')), '9');
      await tester.tap(find.byKey(const Key('inspector-border-remove')));
      await tester.pumpAndSettle();
      expect(controller.document, same(original));
      expect(controller.canUndo, isFalse);
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      final color = borderOf(controller.selectedNode!)!.color;
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('border-color-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('border-color-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('color-value-hex')));
      await tester.enterText(
        find.byKey(const Key('color-value-hex')),
        'AA3344',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      if (find.byKey(const Key('border-color-picker')).evaluate().isNotEmpty) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('border-editor-panel')), findsOneWidget);
      expect(borderOf(controller.selectedNode!)!.color, color);
      await tester.enterText(find.byKey(const Key('border-width-field')), '7');
      await tester.tap(find.byKey(const Key('border-alignment-center')));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(borderOf(controller.selectedNode!), isNull);
      expect(controller.canRedo, isTrue);
      expect(find.byKey(const Key('border-editor-panel')), findsNothing);
      controller.redo();
      expect(borderOf(controller.selectedNode!)!.widths.top, 7);
      await tester.pumpAndSettle();
      final confirmed = controller.document;
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('border-picker-close')));
      await tester.pumpAndSettle();
      expect(controller.document, same(confirmed));
    },
  );
  testWidgets(
    'border panel stays bounded across resize, keyboard and Android back',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('desktop-tool-style')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('inspector-border-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('border-width-sides')));
      await tester.pumpAndSettle();
      for (final size in [
        const Size(940, 500),
        const Size(700, 700),
        const Size(390, 844),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final box = tester.getRect(
          find.byKey(const Key('border-editor-panel')),
        );
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(size.width));
        expect(box.top, greaterThanOrEqualTo(0));
        expect(box.bottom, lessThanOrEqualTo(size.height));
        expect(tester.takeException(), isNull);
      }
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('border-width-left')));
      await tester.enterText(find.byKey(const Key('border-width-left')), '11');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(borderOf(controller.selectedNode!)!.widths.left, 11);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(borderOf(controller.selectedNode!), isNull);
      expect(controller.canUndo, isFalse);
    },
  );
}
