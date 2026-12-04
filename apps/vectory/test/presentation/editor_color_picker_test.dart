import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/editor_color_picker.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  testWidgets('pointer edits commit pending HEX before using its hue', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = _controller();
    addTearDown(controller.dispose);
    await _open(tester, controller);
    await tester.enterText(find.byKey(const Key('color-value-hex')), 'FF0000');
    final rect = tester.getRect(find.byKey(const Key('color-sv')));
    await tester.tapAt(rect.topLeft + Offset(rect.width / 2, rect.height / 2));
    await tester.pumpAndSettle();
    // Half saturation and brightness of the pending red, rather than the
    // previously stored blue or an out-of-order field commit overriding it.
    expect(_color(controller), 0x80804040);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_color(controller), 0x80804040);
    expect(controller.canUndo, isTrue);
  });

  testWidgets(
    'outside click applies a dirty input without blocking the editor',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller);
      await _tapFraction(tester, 'color-hue', .4);
      await tester.enterText(
        find.byKey(const Key('color-value-hex')),
        'ABCDEF',
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(_color(controller), 0x80abcdef);
      expect(controller.document.revision, 1);
      expect(controller.canUndo, isTrue);
      expect(controller.isEditingColor, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop previews and dirty fields apply as one reversible color change',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      final before = controller.selectedNode!;
      await _open(tester, controller);
      expect(
        tester
            .widget<EditorColorPicker>(find.byType(EditorColorPicker))
            .initialColor,
        const Color(0x80123456),
      );
      await _tapFraction(tester, 'color-hue', .7);
      final sv = tester.getRect(find.byKey(const Key('color-sv')));
      final gesture = await tester.startGesture(
        sv.topLeft + sv.size.center(Offset.zero),
      );
      await gesture.moveTo(sv.topLeft + Offset(sv.width * .8, sv.height * .3));
      await gesture.moveTo(sv.topLeft + Offset(sv.width * .4, sv.height * .2));
      await gesture.up();
      await tester.pump();
      expect(controller.document.revision, 0);
      expect(controller.canUndo, isFalse);
      expect((controller.selectedNode! as RectangleNode).fill.value >> 24, 128);
      await tester.enterText(
        find.byKey(const Key('color-value-hex')),
        '00FFAA',
      );
      await tester.tap(find.byKey(const Key('color-picker-apply')));
      await tester.pumpAndSettle();
      expect(find.byType(EditorColorPicker), findsNothing);
      expect(_color(controller), 0x8000ffaa);
      expect(controller.document.revision, 1);
      expect(controller.selectedNode!.position, before.position);
      expect(controller.selectedNode!.size, before.size);
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.selectedNode, before);
      expect(controller.canUndo, isFalse);
      controller.redo();
      await tester.pumpAndSettle();
      expect(_color(controller), 0x8000ffaa);
      expect(tester.takeException(), isNull);
    },
  );

  for (final escape in [false, true]) {
    testWidgets(
      '${escape ? 'Escape' : 'Back'} restores exact color and leaves history unchanged',
      (tester) async {
        _setView(tester, const Size(1200, 900));
        final controller = _controller();
        addTearDown(controller.dispose);
        final before = controller.document;
        await _open(tester, controller);
        await _tapFraction(tester, 'color-alpha', .1);
        await _tapFraction(tester, 'color-hue', .5);
        expect(_color(controller), isNot(0x80123456));
        if (escape) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(find.byType(EditorColorPicker), findsNothing);
        expect(controller.document, same(before));
        expect(controller.canUndo, isFalse);
        expect(controller.isDragging, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'formats commit dirty input before switching and invalid colors stay unchanged',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller);
      await tester.enterText(find.byKey(const Key('color-value-hex')), '#abc');
      await _format(tester, 'rgb');
      expect(_color(controller), 0x80aabbcc);
      await tester.enterText(
        find.byKey(const Key('color-value-rgb')),
        '10, 20, 30',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_color(controller), 0x800a141e);
      await tester.enterText(
        find.byKey(const Key('color-value-rgb')),
        '300, 0, 0',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_color(controller), 0x800a141e);
      await _format(tester, 'hsl');
      await tester.enterText(
        find.byKey(const Key('color-value-hsl')),
        '180°, 100%, 50%',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_color(controller), 0x8000ffff);
      await tester.enterText(
        find.byKey(const Key('color-opacity-field')),
        '25',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_color(controller), 0x4000ffff);
      // Opening the texture controls preserves pending solid edits until an image is added.
      await tester.tap(find.byKey(const Key('color-mode-image')));
      await tester.pump();
      expect(find.text('Color bajo la textura'), findsOneWidget);
      expect(_color(controller), 0x4000ffff);
      await tester.tap(find.byKey(const Key('color-picker-apply')));
      await tester.pumpAndSettle();
      expect(controller.document.revision, 1);
    },
  );

  testWidgets(
    'keyboard adjusts hue without moving the object; selection change invalidates the picker',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      final before = controller.document;
      await _open(tester, controller);
      await _tapFraction(tester, 'color-hue', .5);
      final color = _color(controller);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_color(controller), isNot(color));
      expect(
        controller.selectedNode!.position,
        before.nodeById('shape-1')!.position,
      );
      controller.selectNode('text-1');
      await tester.pumpAndSettle();
      expect(find.byType(EditorColorPicker), findsNothing);
      expect(controller.document, same(before));
      expect(controller.canUndo, isFalse);
    },
  );

  testWidgets(
    'mobile uses the same picker and unchanged apply creates no history',
    (tester) async {
      _setView(tester, const Size(390, 844));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller, mobile: true);
      final rect = tester.getRect(find.byKey(const Key('color-editor-panel')));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(390));
      expect(tester.getSize(find.byKey(const Key('color-hue'))).height, 44);
      await tester.tap(find.byKey(const Key('color-picker-apply')));
      await tester.pumpAndSettle();
      expect(_color(controller), 0x80123456);
      expect(controller.canUndo, isFalse);
      expect(controller.document.revision, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'short landscape surface and software keyboard remain bounded and scrollable',
    (tester) async {
      _setView(tester, const Size(600, 360));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller, mobile: true);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('color-opacity-field')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('color-opacity-field')),
        '75',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(const Key('color-editor-panel')));
      expect(rect.bottom, lessThanOrEqualTo(544));
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'floating panel anchors left of the inspector and leaves the camera stable',
    (tester) async {
      _setView(tester, const Size(1400, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(find.byKey(const Key('desktop-tool-style')));
      await tester.pumpAndSettle();
      final before = _painter(tester).geometry;
      final route = ModalRoute.of(
        tester.element(find.byKey(const Key('editor-viewport'))),
      );
      final barriersBefore = find.byType(ModalBarrier).evaluate().length;
      await tester.tap(find.byKey(const Key('inspector-color-picker-button')));
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byKey(const Key('color-editor-panel')));
      final inspector = tester.getRect(
        find.byKey(const Key('desktop-inspector-panel')),
      );
      expect(panel.right, closeTo(inspector.left - 8, .01));
      expect(panel.width, 300);
      expect(panel.height, 520);
      expect(panel.top, greaterThanOrEqualTo(inspector.top));
      expect(panel.bottom, lessThanOrEqualTo(inspector.bottom));
      expect(find.byType(ModalBarrier).evaluate().length, barriersBefore);
      expect(
        ModalRoute.of(tester.element(find.byType(EditorColorPicker))),
        same(route),
      );
      expect(_painter(tester).geometry, before);
      await tester.tap(find.byKey(const Key('inspector-color-picker-button')));
      await tester.pumpAndSettle();
      expect(find.byType(EditorColorPicker), findsNothing);
      expect(_painter(tester).geometry, before);
      expect(controller.canUndo, isFalse);
    },
  );

  testWidgets(
    'canvas wheel stays active and an outside click selects a layer after applying',
    (tester) async {
      _setView(tester, const Size(1400, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller);
      await _tapFraction(tester, 'color-hue', .7);
      final color = _color(controller);
      final before = _painter(tester).geometry;
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(350, 260),
          scrollDelta: Offset(0, 40),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EditorColorPicker), findsOneWidget);
      expect(_painter(tester).geometry, isNot(before));
      expect(controller.document.revision, 0);
      await tester.tap(find.byKey(const Key('layer-text-1')));
      await tester.pumpAndSettle();
      expect(controller.selectedNodeId, 'text-1');
      expect(find.byType(EditorColorPicker), findsNothing);
      expect(
        (controller.document.nodeById('shape-1')! as RectangleNode).fill.value,
        color,
      );
      expect(controller.document.revision, 1);
      controller.undo();
      expect(
        (controller.document.nodeById('shape-1')! as RectangleNode).fill.value,
        0x80123456,
      );
    },
  );

  testWidgets(
    'floating panel follows window size and shortcuts finish its transaction',
    (tester) async {
      _setView(tester, const Size(1400, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller);
      final before = _painter(tester).geometry;
      await _tapFraction(tester, 'color-hue', .8);
      for (final size in [
        const Size(940, 500),
        const Size(700, 700),
        const Size(390, 844),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final panel = tester.getRect(
          find.byKey(const Key('color-editor-panel')),
        );
        expect(panel.left, greaterThanOrEqualTo(0));
        expect(panel.right, lessThanOrEqualTo(size.width));
        expect(panel.top, greaterThanOrEqualTo(0));
        expect(panel.bottom, lessThanOrEqualTo(size.height));
        expect(_painter(tester).geometry, before);
        expect(tester.takeException(), isNull);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(EditorColorPicker), findsNothing);
      expect(_color(controller), 0x80123456);
      expect(controller.canRedo, isTrue);
    },
  );

  testWidgets(
    'outside layer action applies color and acts on the first click',
    (tester) async {
      _setView(tester, const Size(1400, 900));
      final controller = _controller();
      addTearDown(controller.dispose);
      await _open(tester, controller);
      await _tapFraction(tester, 'color-hue', .7);
      final color = _color(controller);
      await tester.tap(find.byKey(const Key('layer-lock-shape-1')));
      await tester.pumpAndSettle();
      expect(find.byType(EditorColorPicker), findsNothing);
      expect(controller.selectedNode!.locked, isTrue);
      expect(_color(controller), color);
      expect(controller.document.revision, 2);
      controller.undo();
      expect(controller.selectedNode!.locked, isFalse);
      expect(_color(controller), color);
      controller.undo();
      expect(_color(controller), 0x80123456);
    },
  );
}

DocumentPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find
                  .descendant(
                    of: find.byKey(const Key('editor-viewport')),
                    matching: find.byType(CustomPaint),
                  )
                  .first,
            )
            .painter!
        as DocumentPainter;

EditorController _controller() {
  final document = VectoryDocument.sample();
  final rectangle = document.nodeById('shape-1')! as RectangleNode;
  return EditorController(
    initialDocument: document.replaceNode(
      rectangle.copyWith(fill: const ArgbColor(0x80123456)),
      incrementRevision: false,
    ),
  )..selectNode('shape-1');
}

int _color(EditorController controller) =>
    (controller.selectedNode! as RectangleNode).fill.value;

Future<void> _open(
  WidgetTester tester,
  EditorController controller, {
  bool mobile = false,
}) async {
  await tester.pumpWidget(VectoryApp(controller: controller));
  await tester.tap(
    find.byKey(Key('${mobile ? 'mobile' : 'desktop'}-tool-style')),
  );
  await tester.pumpAndSettle();
  final button = find.byKey(const Key('inspector-color-picker-button'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(find.byType(EditorColorPicker), findsOneWidget);
}

Future<void> _tapFraction(WidgetTester tester, String key, double x) async {
  final rect = tester.getRect(find.byKey(Key(key)));
  await tester.tapAt(rect.topLeft + Offset(rect.width * x, rect.height / 2));
  await tester.pumpAndSettle();
}

Future<void> _format(WidgetTester tester, String format) async {
  await tester.tap(find.byKey(const Key('color-format-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('color-format-$format')));
  await tester.pumpAndSettle();
}

void _setView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
