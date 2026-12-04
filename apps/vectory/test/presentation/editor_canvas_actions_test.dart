import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/editor_top_bar.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  testWidgets('arrows move a canvas selection and Delete removes it', (
    tester,
  ) async {
    _view(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final original = controller.selectedNode!;
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('desktop-tool-style')));
    await tester.pumpAndSettle();
    await tester.tapAt(_shapePoint(tester, original));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.position.x, original.position.x + 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(controller.document.nodeById(original.id), isNull);
    controller.undo();
    expect(
      controller.document.nodeById(original.id)!.position.x,
      original.position.x + 1,
    );
  });

  testWidgets('editing an inspector field keeps the Delete key local', (
    tester,
  ) async {
    _view(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('desktop-tool-size')));
    await tester.pumpAndSettle();
    final width = find.descendant(
      of: find.byKey(const Key('inspector-width-field')),
      matching: find.byType(EditableText),
    );
    await tester.tap(width);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(controller.document.nodeById('shape-1'), isNotNull);
    expect(controller.document.revision, 0);
  });

  testWidgets('keyboard clipboard pastes multiple objects into another tab', (
    tester,
  ) async {
    _view(tester, const Size(1200, 900));
    final initial = EditorController();
    addTearDown(initial.dispose);
    for (final node in initial.document.activeArtboard.nodes) {
      initial.toggleNodeSelection(node.id);
    }
    expect(initial.groupSelection(), isTrue);
    final originalGroup = initial.selectedNode! as GroupNode;
    initial.addRectangle();
    initial.toggleNodeSelection(originalGroup.id);
    final originals = initial.document.activeArtboard.nodes;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? clipboard;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String?;
      } else if (call.method == 'Clipboard.getData') {
        return {'text': clipboard};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(VectoryApp(controller: initial));
    await tester.pumpAndSettle();
    await _control(tester, LogicalKeyboardKey.keyC);
    expect(clipboard, contains('Vectory'));
    await _control(tester, LogicalKeyboardKey.keyN);
    final workspace = tester
        .widget<EditorTopBar>(find.byType(EditorTopBar))
        .workspace;
    final target = workspace.active!;
    expect(target, isNot(initial));
    expect(target.document.activeArtboard.nodes, isEmpty);
    await _control(tester, LogicalKeyboardKey.keyV);
    expect(target.document.activeArtboard.nodes, hasLength(originals.length));
    expect(target.selectedNodeIds, hasLength(originals.length));
    expect(
      target.document.activeArtboard.nodes.map((node) => node.id),
      isNot(contains(originals.first.id)),
    );
    final pastedGroup = target.document.activeArtboard.nodes
        .whereType<GroupNode>()
        .single;
    expect(
      pastedGroup.children.map((node) => node.name),
      originalGroup.children.map((node) => node.name),
    );
    expect(
      pastedGroup.children.map((node) => node.id),
      isNot(contains(originalGroup.children.first.id)),
    );
    final pastedNodes = target.document.activeArtboard.nodes;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      target.document.nodeById(pastedGroup.children.first.id)!.position.y,
      pastedGroup.children.first.position.y + 1,
    );
    expect(
      target.document.nodeById(pastedNodes.last.id)!.position.y,
      pastedNodes.last.position.y + 1,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(target.document.activeArtboard.nodes, isEmpty);
    target.undo();
    expect(target.document.activeArtboard.nodes, hasLength(pastedNodes.length));
    target.undo();
    expect(target.document.activeArtboard.nodes, pastedNodes);
    target.undo();
    expect(target.document.activeArtboard.nodes, isEmpty);
    expect(initial.document.activeArtboard.nodes, originals);
  });

  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('canvas context actions target an object at $size', (
      tester,
    ) async {
      _view(tester, size);
      final controller = EditorController();
      addTearDown(controller.dispose);
      final shape = controller.document.nodeById('shape-1')!;
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      final point = _shapePoint(tester, shape);
      if (size.width > 900) {
        await tester.tapAt(
          point,
          buttons: kSecondaryMouseButton,
          kind: PointerDeviceKind.mouse,
        );
      } else {
        await tester.longPressAt(point);
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('canvas-action-copy')), findsOneWidget);
      expect(find.byKey(const Key('canvas-action-paste')), findsOneWidget);
      expect(find.text('Mover arriba'), findsNothing);
      expect(find.text('Mover a la derecha'), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('canvas-action-copy'))).width,
        lessThan(205),
      );
      expect(find.byType(Divider), findsWidgets);
      if (size.width < 900) {
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        final text = controller.document.nodeById('text-1')!;
        await tester.longPressAt(_shapePoint(tester, text));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Añadir a la selección'));
        await tester.pumpAndSettle();
        expect(controller.selectedNodeIds, {'shape-1', 'text-1'});
        await tester.longPressAt(point);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('canvas-action-delete')));
      await tester.pumpAndSettle();
      expect(controller.document.nodeById(shape.id), isNull);
      if (size.width < 900) {
        expect(controller.document.nodeById('text-1'), isNull);
      }
    });
  }

  testWidgets('import image is inside the object dropdown', (tester) async {
    _view(tester, const Size(1200, 900));
    final controller = EditorController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('import-image-button')), findsNothing);
    await tester.tap(find.byKey(const Key('create-shape-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('import-image-menu-item')), findsOneWidget);
  });
}

Offset _shapePoint(WidgetTester tester, DocumentNode node) {
  final view = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is DocumentPainter,
  );
  final geometry =
      (tester.widget<CustomPaint>(view).painter! as DocumentPainter).geometry;
  final point = Offset(
    node.position.x + node.size.width * .2,
    node.position.y + node.size.height * .75,
  );
  return tester.getTopLeft(view) + geometry.offset + point * geometry.scale;
}

Future<void> _control(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
