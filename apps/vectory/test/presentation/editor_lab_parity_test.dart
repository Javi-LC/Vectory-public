import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/document_painter.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  testWidgets(
    'desktop follows the approved Lab order, dimensions and movement modes',
    (tester) async {
      _view(tester, const Size(1400, 900));
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      expect(
        tester.getSize(find.byKey(const Key('persistent-layers-panel'))).width,
        288,
      );
      expect(
        tester.getSize(find.byKey(const Key('active-document-tab'))),
        const Size(136, 34),
      );
      expect(find.text('Movimiento preciso'), findsNothing);
      expect(find.text('Respecto a'), findsOneWidget);
      expect(find.byKey(const Key('inspector-precision-pad')), findsOneWidget);
      expect(find.text('Flechas'), findsOneWidget);
      expect(find.text('Pad'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('inspector-x-field'))).dy,
        lessThan(
          tester
              .getBottomLeft(find.byKey(const Key('inspector-precision-pad')))
              .dy,
        ),
      );
      final original = controller.selectedNode;
      await tester.drag(
        find.byKey(const Key('inspector-precision-pad')),
        const Offset(60, 20),
      );
      await tester.pumpAndSettle();
      expect(controller.document.revision, 1);
      controller.undo();
      expect(controller.selectedNode, original);
      await tester.tap(find.byKey(const Key('movement-arrows-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nudge-right')));
      await tester.pumpAndSettle();
      expect(controller.selectedNode!.position.x, original!.position.x + 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shape dropdown creates the chosen real primitive and retains its glyph',
    (tester) async {
      _view(tester, const Size(1400, 900));
      final controller = EditorController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.tap(find.byKey(const Key('create-shape-menu')));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Elipse'), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elipse'));
      await tester.pumpAndSettle();
      expect((controller.selectedNode! as ShapeNode).kind, ShapeKind.ellipse);
      await tester.tap(find.byKey(const Key('create-rectangle-button')));
      await tester.pumpAndSettle();
      expect(
        controller.document.activeArtboard.nodes.whereType<ShapeNode>(),
        hasLength(2),
      );
      controller.undo();
      expect(
        controller.document.activeArtboard.nodes.whereType<ShapeNode>(),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'switching real tabs restores its document and camera; close slot alone reveals X',
    (tester) async {
      _view(tester, const Size(1400, 900));
      final initial = EditorController()..selectNode('shape-1');
      addTearDown(initial.dispose);
      await tester.pumpWidget(VectoryApp(controller: initial));
      await tester.tap(find.byKey(const Key('zoom-in')));
      await tester.pumpAndSettle();
      final camera = _painter(tester).geometry;
      await tester.tap(find.byKey(const Key('new-document-button')));
      await tester.pumpAndSettle();
      expect(find.text('Proyecto 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('create-text-button')));
      await tester.pumpAndSettle();
      expect(
        _painter(tester).document.activeArtboard.nodes.single,
        isA<TextNode>(),
      );
      await tester.tap(find.text('Composición'));
      await tester.pumpAndSettle();
      expect(_painter(tester).document, initial.document);
      expect(_painter(tester).geometry, camera);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(find.text('Composición')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('close-document-document-1')),
        findsNothing,
      );
      await mouse.moveTo(
        tester.getCenter(
          find.byKey(const ValueKey('document-close-slot-document-1')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('close-document-document-1')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('close-document-document-1')));
      await tester.pumpAndSettle();
      expect(_painter(tester).document.activeArtboard.name, 'Proyecto 1');
      await tester.tap(find.byKey(const Key('home-button')));
      await tester.pumpAndSettle();
      expect(find.text('Espacio de trabajo'), findsOneWidget);
      await tester.tap(find.text('Composición').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(_painter(tester).geometry, camera);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'narrow Home creates a real named project inside its shared dropdown',
    (tester) async {
      _view(tester, const Size(393, 852));
      final initial = EditorController();
      addTearDown(initial.dispose);
      await tester.pumpWidget(VectoryApp(controller: initial));
      await tester.tap(find.byKey(const Key('home-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crear').first);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.byKey(const ValueKey('home-create-custom')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('home-field-Nombre')),
        'Prueba móvil',
      );
      await tester.enterText(
        find.byKey(const ValueKey('home-field-Ancho · px')),
        '480',
      );
      await tester.enterText(
        find.byKey(const ValueKey('home-field-Alto · px')),
        '640',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Crear'));
      await tester.pumpAndSettle();
      expect(_painter(tester).document.activeArtboard.name, 'Prueba móvil');
      expect(
        _painter(tester).document.activeArtboard.size,
        const Size2(480, 640),
      );
      expect(initial.document.activeArtboard.name, 'Composición');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('overflow tabs keep their identity across narrow/wide layouts', (
    tester,
  ) async {
    _view(tester, const Size(1400, 900));
    final initial = EditorController();
    addTearDown(initial.dispose);
    await tester.pumpWidget(VectoryApp(controller: initial));
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.byKey(const Key('new-document-button')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('tab-scroll-left')), findsOneWidget);
    expect(find.text('Proyecto 9'), findsOneWidget);
    tester.view.physicalSize = const Size(393, 852);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-scroll-right')));
    await tester.pumpAndSettle();
    expect(find.text('Proyecto 9'), findsOneWidget);
    tester.view.physicalSize = const Size(2000, 1000);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tab-scroll-left')), findsNothing);
    expect(find.text('Composición'), findsOneWidget);
    expect(find.text('Proyecto 9'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mobile has the actual Lab mode selector, pad and coordinate rulers',
    (tester) async {
      _view(tester, const Size(393, 852));
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(VectoryApp(controller: controller));
      expect(find.byKey(const Key('mobile-create-button')), findsNothing);
      expect(find.byKey(const Key('window-close-button')), findsNothing);
      expect(find.byKey(const Key('inspector-precision-pad')), findsOneWidget);
      final touchTools = find.text('Reglas y controles táctiles');
      await tester.ensureVisible(touchTools);
      await tester.tap(touchTools);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-mode-pad')), findsOneWidget);
      final before = controller.selectedNode;
      await tester.ensureVisible(
        find.byKey(const ValueKey('touch-pad-surface')),
      );
      final touchPadGesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('touch-pad-surface'))),
        kind: PointerDeviceKind.touch,
      );
      await touchPadGesture.moveBy(const Offset(80, 0));
      await tester.pump();
      expect(controller.isDragging, isTrue);
      await touchPadGesture.up();
      await tester.pumpAndSettle();
      expect(controller.document.revision, 1);
      controller.undo();
      expect(controller.selectedNode, before);
      // Mode icons are exactly the copied Lab Material symbols.
      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-mode-coordinates')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

DocumentPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byKey(const Key('editor-viewport')),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is CustomPaint &&
                      widget.painter is DocumentPainter,
                ),
              ),
            )
            .painter!
        as DocumentPainter;

void _view(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });
}
