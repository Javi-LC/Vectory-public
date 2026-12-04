import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/presentation/editor_sidebar.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  testWidgets(
    'opened documents expand their tree and subsequent edits preserve collapsed groups',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      controller.restoreDocument(const DocumentCodec().encode(_treeDocument()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-shape-1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('expand-group-outer')));
      await tester.pumpAndSettle();
      controller.setNodeLocked('outer', true);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-shape-1')), findsNothing);
    },
  );
  testWidgets(
    'Lab tree starts expanded and preserves its indentation and font',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController(initialDocument: _treeDocument())
        ..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      expect(find.byKey(const Key('layer-outer')), findsOneWidget);
      expect(find.byKey(const Key('layer-inner')), findsOneWidget);
      expect(find.byKey(const Key('layer-shape-1')), findsOneWidget);
      final outer = tester.getTopLeft(find.text('Exterior'));
      final inner = tester.getTopLeft(find.text('Interior'));
      final shapeName = find.descendant(
        of: find.byKey(const Key('layer-shape-1')),
        matching: find.text('Tarjeta'),
      );
      expect(inner.dx - outer.dx, 21);
      expect(tester.getTopLeft(shapeName).dx - inner.dx, 21);
      final style = tester.widget<Text>(shapeName).style!;
      expect(style.fontSize, 13.5);
      expect(style.fontWeight, FontWeight.w600);
      expect(
        Theme.of(tester.element(shapeName)).textTheme.bodyMedium!.fontFamily,
        'Inter',
      );
      expect(tester.getSize(find.byKey(const Key('layer-shape-1'))).height, 46);

      await tester.tap(find.byKey(const Key('expand-group-outer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-inner')), findsNothing);
      expect(find.byKey(const Key('layer-shape-1')), findsNothing);
      expect(controller.document.revision, 0);
      await tester.tap(find.byKey(const Key('expand-group-outer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-shape-1')), findsOneWidget);
    },
  );

  testWidgets('row lock and eye operate without selecting a different layer', (
    tester,
  ) async {
    _setView(tester, const Size(1200, 900));
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byKey(const Key('layer-text-1'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('layer-lock-text-1')));
    await tester.pumpAndSettle();
    expect(controller.document.nodeById('text-1')!.locked, isTrue);
    expect(controller.selectedNodeId, 'shape-1');
    await tester.tap(find.byKey(const Key('layer-visibility-text-1')));
    await tester.pumpAndSettle();
    expect(controller.document.nodeById('text-1')!.visible, isFalse);
    expect(controller.selectedNodeId, 'shape-1');
    await mouse.moveTo(const Offset(800, 500));
    await tester.pumpAndSettle();
    final action = find.byKey(const Key('layer-lock-text-1'));
    expect(
      tester
          .widget<AnimatedOpacity>(
            find
                .ancestor(of: action, matching: find.byType(AnimatedOpacity))
                .first,
          )
          .opacity,
      1,
    );
    controller.undo();
    controller.undo();
    await tester.pumpAndSettle();
    expect(controller.document.nodeById('text-1')!.visible, isTrue);
    expect(controller.document.nodeById('text-1')!.locked, isFalse);
    await mouse.removePointer();
  });

  testWidgets(
    'locked and hidden layers explain why the inspector cannot edit',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(find.byKey(const Key('layer-lock-shape-1')));
      await tester.pumpAndSettle();
      expect(find.text('Capa bloqueada'), findsOneWidget);
      expect(find.byKey(const Key('inspector-x-field')), findsNothing);
      await tester.tap(find.byKey(const Key('layer-lock-shape-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('layer-visibility-shape-1')));
      await tester.pumpAndSettle();
      expect(find.text('Capa oculta'), findsOneWidget);
      await tester.tap(find.byKey(const Key('layer-visibility-shape-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-x-field')), findsOneWidget);
    },
  );

  testWidgets(
    'inherited states are visible in the tree without mutating children',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController(initialDocument: _treeDocument())
        ..selectNode('outer');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(find.byKey(const Key('layer-lock-outer')));
      await tester.pumpAndSettle();
      final childLock = tester.widget<IconButton>(
        find.descendant(
          of: find.byKey(const Key('layer-lock-shape-1')),
          matching: find.byType(IconButton),
        ),
      );
      expect(childLock.onPressed, isNull);
      expect(childLock.tooltip, 'Bloqueada por su grupo');
      expect(controller.document.nodeById('shape-1')!.locked, isFalse);
      await tester.tap(find.byKey(const Key('layer-lock-outer')));
      await tester.pumpAndSettle();
      final restored = tester.widget<IconButton>(
        find.descendant(
          of: find.byKey(const Key('layer-lock-shape-1')),
          matching: find.byType(IconButton),
        ),
      );
      expect(restored.onPressed, isNotNull);
    },
  );

  testWidgets(
    'right click offers state actions and disables delete for a locked node',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController()..setNodeLocked('shape-1', true);
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(
        find.byKey(const Key('layer-shape-1')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Desbloquear capa'), findsOneWidget);
      expect(
        tester
            .widget<PopupMenuItem>(find.byKey(const Key('delete-node-button')))
            .enabled,
        isFalse,
      );
      await tester.tap(find.text('Desbloquear capa'));
      await tester.pumpAndSettle();
      expect(controller.selectedNode!.locked, isFalse);
      expect(controller.canEditSelectedNode, isTrue);
    },
  );

  testWidgets(
    'tree options expand and collapse without changing the document',
    (tester) async {
      _setView(tester, const Size(1200, 900));
      final controller = EditorController(initialDocument: _treeDocument());
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(find.byKey(const Key('layer-tree-options')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contraer todos los grupos'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-shape-1')), findsNothing);
      await tester.tap(find.byKey(const Key('layer-tree-options')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expandir todos los grupos'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('layer-shape-1')), findsOneWidget);
      expect(controller.document.revision, 0);
    },
  );

  testWidgets('deep tree fits the mobile drawer with enlarged text', (
    tester,
  ) async {
    _setView(tester, const Size(320, 680));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = EditorController(
      initialDocument: _treeDocument(depth: 12),
    )..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.tap(find.byKey(const Key('layers-button')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('layer-shape-1')),
      160,
      scrollable: find.descendant(
        of: find.byType(EditorSidebar),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('layer-lock-shape-1')));
    await tester.pumpAndSettle();
    expect(controller.selectedNode!.locked, isTrue);
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollbar), findsNothing);
  });
}

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

VectoryDocument _treeDocument({int depth = 2}) {
  DocumentNode node = VectoryDocument.sample().nodeById('shape-1')!;
  for (var level = depth - 1; level >= 0; level--) {
    node = GroupNode(
      id: level == 0
          ? 'outer'
          : level == 1
          ? 'inner'
          : 'g-$level',
      name: level == 0
          ? 'Exterior'
          : level == 1
          ? 'Interior'
          : 'Grupo $level',
      children: [node],
    );
  }
  return VectoryDocument(
    id: 'tree',
    revision: 0,
    artboards: [
      Artboard(
        id: 'artboard',
        name: 'Árbol',
        size: const Size2(800, 600),
        background: const ArgbColor(0xffffffff),
        nodes: [node],
      ),
    ],
  );
}
