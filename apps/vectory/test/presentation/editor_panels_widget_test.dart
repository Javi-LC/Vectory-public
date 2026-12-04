import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/editor_shell_style.dart';
import 'package:vectory/src/presentation/editor_text_controls.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final (size, prefix) in [
    (const Size(1200, 900), 'desktop'),
    (const Size(393, 852), 'mobile'),
  ]) {
    testWidgets(
      '$prefix inspector switches exclusive views and toggles its active tool',
      (tester) async {
        _setView(tester, size);
        final controller = EditorController()..selectNode('shape-1');
        addTearDown(controller.dispose);
        final document = controller.document;
        await tester.pumpWidget(VectoryApp(controller: controller));
        await tester.pumpAndSettle();

        final fields = {
          'move': 'inspector-x-field',
          'size': 'inspector-width-field',
          'style': 'inspector-color-field',
          'vector': 'style-corner-radius-field',
          'text': 'inspector-font-size-field',
        };
        Future<void> tapTool(String mode) async {
          await tester.tap(find.byKey(Key('$prefix-tool-$mode')));
          await tester.pumpAndSettle();
        }

        void expectOnly(String? mode) {
          for (final entry in fields.entries) {
            expect(
              find.byKey(Key(entry.value)),
              entry.key == mode ? findsOneWidget : findsNothing,
            );
          }
        }

        expectOnly('move');
        await tapTool('size');
        expectOnly('size');
        await tapTool('style');
        expectOnly('style');
        await tapTool('vector');
        expectOnly('vector');
        await tapTool('vector');
        expectOnly(null);
        await tapTool('vector');
        expectOnly('vector');

        controller.selectNode('text-1');
        await tester.pumpAndSettle();
        await tapTool('text');
        expectOnly('text');
        await tapTool('text');
        expectOnly(null);
        expect(find.byType(EditorCanvasTextBar), findsOneWidget);
        await tapTool('text');
        controller.selectNode('shape-1');
        await tester.pumpAndSettle();
        expectOnly('move');
        expect(find.byKey(Key('$prefix-tool-text')), findsNothing);
        expect(find.byKey(Key('$prefix-inspector-toggle')), findsNothing);
        expect(controller.document, same(document));
        expect(controller.canUndo, isFalse);
      },
    );
  }

  testWidgets('returning to a mobile tool restores its own scroll', (
    tester,
  ) async {
    _setView(tester, const Size(393, 700));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();

    ScrollPosition scroll() =>
        Scrollable.of(tester.element(find.byKey(const Key('node-inspector'))))
            .position;
    final move = scroll();
    expect(move.maxScrollExtent, greaterThan(40));
    move.jumpTo(40);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mobile-tool-size')));
    await tester.pumpAndSettle();
    expect(scroll().pixels, 0);
    await tester.tap(find.byKey(const Key('mobile-tool-move')));
    await tester.pumpAndSettle();
    expect(scroll().pixels, 40);
    expect(controller.document.revision, 0);
  });

  testWidgets('ratio lock changes both dimensions in one reversible commit', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final before = controller.selectedNode!;
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.tap(find.byKey(const Key('desktop-tool-size')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Tamaño y rotación')).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('desktop-inspector-panel'))).dy +
            110,
      ),
    );
    final lock = find.byKey(const Key('inspector-ratio-lock'));
    expect(
      tester
          .widget<IconButton>(
            find.descendant(of: lock, matching: find.byType(IconButton)),
          )
          .isSelected,
      isFalse,
    );
    await tester.tap(lock);
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('inspector-width-field'));
    await tester.enterText(field, '${before.size.width * 2}');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      controller.selectedNode!.size,
      Size2(before.size.width * 2, before.size.height * 2),
    );
    expect(controller.document.revision, 1);
    controller.undo();
    await tester.pumpAndSettle();
    expect(controller.selectedNode, before);
  });

  testWidgets('document updates preserve dirty field input and caret', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    final field = find.byKey(const Key('inspector-x-field'));
    final editable = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    final stateBefore = tester.state<EditableTextState>(editable);
    await tester.enterText(field, '245');
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '245',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    await tester.pump();

    controller.nudgeSelected(x: 1, y: 10);
    await tester.pumpAndSettle();
    expect(tester.state<EditableTextState>(editable), same(stateBefore));
    final text = tester.widget<EditableText>(editable).controller;
    expect(text.text, '245');
    expect(text.selection.baseOffset, 2);

    final documentBeforeTheme = controller.document;
    await tester.pumpWidget(
      VectoryApp(
        controller: controller,
        accentColor: Colors.teal,
        panelColors: const EditorPanelColors(control: Color(0xff2b2b2e)),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.document, same(documentBeforeTheme));
    expect(tester.state<EditableTextState>(editable), same(stateBefore));
    expect(text.text, '245');
    expect(text.selection.baseOffset, 2);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.position, const Vec2(245, 180));
    expect(controller.document.revision, 2);
    controller.undo();
    await tester.pumpAndSettle();
    expect(text.text, '191');
  });

  testWidgets('Escape discards uncommitted numerical input', (tester) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    final field = find.byKey(const Key('inspector-x-field'));
    await tester.enterText(field, '999');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.position.x, 190);
    expect(controller.document.revision, 0);
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.controller.text, '190');
  });

  testWidgets(
    'right-click layer actions target that layer and remain undoable',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));

      await tester.tap(
        find.byKey(const Key('layer-text-1')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(controller.selectedNodeId, 'text-1');
      expect(controller.document.revision, 0);
      await tester.tap(find.byKey(const Key('delete-node-button')));
      await tester.pumpAndSettle();
      expect(controller.document.nodeById('text-1'), isNull);
      expect(controller.document.nodeById('shape-1'), isNotNull);
      controller.undo();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-text-1')), findsOneWidget);
    },
  );

  testWidgets(
    'layer drag nests and the contextual action extracts from a group',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController(nodeIdGenerator: () => 'new-group');
      addTearDown(controller.dispose);
      controller.addGroup();
      await tester.pumpWidget(VectoryApp(controller: controller));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('layer-text-1'))),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('layer-new-group'))),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        controller.document.locateNode('text-1')?.parentNodeId,
        'new-group',
      );
      expect(find.byKey(const Key('layer-text-1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('expand-group-new-group')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-text-1')), findsNothing);
      for (var index = 0; index < 2; index++) {
        await tester.tap(find.byKey(const Key('expand-group-new-group')));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-text-1')), findsNothing);
      await tester.tap(find.byKey(const Key('expand-group-new-group')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('layer-text-1')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sacar del grupo'));
      await tester.pumpAndSettle();
      expect(controller.document.locateNode('text-1')?.parentNodeId, isNull);
      controller.undo();
      await tester.pumpAndSettle();
      expect(
        controller.document.locateNode('text-1')?.parentNodeId,
        'new-group',
      );
    },
  );

  testWidgets(
    'Geometry opens the visual corner editor and independent radii undo together',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      final before = controller.selectedNode! as RectangleNode;
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(find.byKey(const Key('desktop-tool-vector')));
      await tester.pumpAndSettle();
      final perCorner = find.byKey(const Key('style-radius-individual'));
      expect(
        find.byKey(const Key('style-corner-radius-field')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('inspector-corner-topLeft')), findsOneWidget);
      expect(
        find.byKey(const Key('inspector-corner-topRight')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('inspector-corner-bottomLeft')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('inspector-corner-bottomRight')),
        findsOneWidget,
      );
      final linkButton = tester.widget<IconButton>(perCorner);
      expect(linkButton.isSelected, isTrue);
      await tester.tap(perCorner);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('inspector-corner-bottomRight')),
        '25',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final expected = before.cornerRadii.withCorner(
        NodeCorner.bottomRight,
        25,
      );
      expect((controller.selectedNode! as RectangleNode).cornerRadii, expected);
      expect(controller.document.revision, 1);
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.selectedNode, before);

      final sliderStart = controller.selectedNode! as RectangleNode;
      final revisionBeforeSlider = controller.document.revision;
      await tester.drag(
        find.byKey(const Key('corner-radius-slider')),
        const Offset(48, 0),
      );
      await tester.pumpAndSettle();
      final sliderResult = controller.selectedNode! as RectangleNode;
      expect(sliderResult.cornerRadii.bottomRight, greaterThan(32));
      expect(controller.document.revision, revisionBeforeSlider + 1);
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.selectedNode, sliderStart);
    },
  );

  testWidgets('blank mixed radius accepts both the wheel and a typed radius', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final original = controller.selectedNode! as RectangleNode;
    controller.updateSelectedCornerRadius(17, corner: NodeCorner.topRight);
    final mixed = (controller.selectedNode! as RectangleNode).cornerRadii;
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.tap(find.byKey(const Key('desktop-tool-vector')));
    await tester.pumpAndSettle();
    final general = find.byKey(const Key('style-corner-radius-field'));
    final editable = find.descendant(
      of: general,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).controller.text, isEmpty);
    expect(find.byKey(const Key('inspector-corner-topRight')), findsOneWidget);
    await tester.tap(editable);
    await tester.pumpAndSettle();
    tester.binding.handlePointerEvent(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: tester.getCenter(editable),
        scrollDelta: const Offset(0, -100),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      (controller.selectedNode! as RectangleNode).cornerRadii,
      CornerRadii.all(original.cornerRadius + 1),
    );
    expect(find.byKey(const Key('inspector-corner-topRight')), findsOneWidget);
    controller.undo();
    await tester.pumpAndSettle();
    expect((controller.selectedNode! as RectangleNode).cornerRadii, mixed);
    expect(tester.widget<EditableText>(editable).controller.text, isEmpty);
    expect(find.byKey(const Key('inspector-corner-topRight')), findsOneWidget);
    await tester.enterText(general, '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      (controller.selectedNode! as RectangleNode).cornerRadii,
      const CornerRadii.all(9),
    );
    expect(find.byKey(const Key('inspector-corner-topRight')), findsOneWidget);
  });

  testWidgets('radius fields filter input and clamp silently to their limits', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final initial = controller.selectedNode! as RectangleNode;
    final maxRadius = initial.size.height / 2;
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.tap(find.byKey(const Key('desktop-tool-vector')));
    await tester.pumpAndSettle();
    final general = find.byKey(const Key('style-corner-radius-field'));
    String contents(Finder field) => tester
        .widget<EditableText>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        )
        .controller
        .text;
    Future<void> submit(Finder field, String text) async {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    final originalInput = contents(general);
    await submit(general, 'abc');
    await submit(general, '-');
    expect(contents(general), originalInput);
    expect(controller.selectedNode, initial);
    await submit(general, '999999');
    expect(
      (controller.selectedNode! as RectangleNode).cornerRadii,
      CornerRadii.all(maxRadius),
    );
    await submit(general, '999999');
    expect(contents(general), maxRadius.toStringAsFixed(0));

    await tester.tap(find.byKey(const Key('style-radius-individual')));
    await tester.pumpAndSettle();
    final corner = find.byKey(const Key('inspector-corner-bottomLeft'));
    await submit(corner, '-999999');
    expect(contents(corner), '0');
    expect(
      (controller.selectedNode! as RectangleNode).cornerRadii,
      CornerRadii.all(maxRadius).withCorner(NodeCorner.bottomLeft, 0),
    );
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('independent corner fields preserve other corners', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final before = controller.selectedNode! as RectangleNode;
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.tap(find.byKey(const Key('desktop-tool-vector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('style-radius-individual')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('inspector-corner-topRight')),
      '14',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      (controller.selectedNode! as RectangleNode).cornerRadii,
      before.cornerRadii.withCorner(NodeCorner.topRight, 14),
    );
    expect(controller.document.revision, 1);
  });

  testWidgets('panels fit mobile and tablet widths with enlarged text', (
    tester,
  ) async {
    _setView(tester, const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    for (final size in [
      const Size(320, 640),
      const Size(393, 852),
      const Size(720, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      for (final section in ['move', 'size', 'style', 'vector']) {
        await tester.tap(find.byKey(Key('mobile-tool-$section')));
        await tester.pumpAndSettle();
        if (section == 'vector') {
          expect(
            find.byKey(const Key('inspector-corner-bottomLeft')),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byKey(const Key('layers-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}

void _setView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
