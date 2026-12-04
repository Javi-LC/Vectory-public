import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/document_export.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/presentation/vectory_app.dart';
import 'package:vectory/src/presentation/document_painter.dart';

void main() {
  testWidgets('shows the production editor shell', (tester) async {
    await tester.pumpWidget(const VectoryApp());

    expect(find.text('V'), findsOneWidget);
    expect(find.text('Composición'), findsOneWidget);
    expect(find.byKey(const Key('active-document-tab')), findsOneWidget);
    expect(find.byKey(const Key('unsaved-indicator')), findsOneWidget);
    expect(find.byKey(const Key('editor-viewport')), findsOneWidget);
    expect(find.byKey(const Key('revision-label')), findsNothing);
    expect(find.byKey(const Key('persistence-status')), findsNothing);
    expect(find.byKey(const Key('round-trip-button')), findsNothing);
    expect(find.byKey(const Key('undo-button')), findsNothing);
    await tester.tap(find.byKey(const Key('project-actions-button')));
    await tester.pumpAndSettle();
    expect(find.text('Abrir copia local'), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
    expect(find.text('Deshacer'), findsOneWidget);
  });

  testWidgets('saving clears the document dirty indicator', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController(documentStore: _WidgetStore());
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    expect(find.byKey(const Key('unsaved-indicator')), findsOneWidget);

    await tester.tap(find.byKey(const Key('project-actions-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(controller.hasUnsavedChanges, isFalse);
    expect(find.byKey(const Key('unsaved-indicator')), findsNothing);
    expect(find.text('Guardado local · rev 0'), findsOneWidget);
  });

  testWidgets('asks before replacing unsaved work', (tester) async {
    final controller = EditorController(documentStore: _WidgetStore());
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    await tester.tap(find.byKey(const Key('project-actions-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir copia local'));
    await tester.pumpAndSettle();

    expect(find.text('Descartar cambios'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(controller.hasUnsavedChanges, isTrue);

    await tester.tap(find.byKey(const Key('project-actions-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir copia local'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar y abrir'));
    await tester.pumpAndSettle();

    expect(controller.hasUnsavedChanges, isFalse);
    expect(find.text('Documento abierto · rev 0'), findsOneWidget);
  });

  testWidgets('creates and deletes a layer from the responsive panel', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController(nodeIdGenerator: () => 'new-shape');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    await tester.tap(find.byKey(const Key('layers-button')));
    await tester.pumpAndSettle();
    expect(find.text('Capas'), findsWidgets);

    await tester.tap(find.byKey(const Key('add-layer-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-rectangle-button')));
    await tester.pumpAndSettle();
    expect(controller.selectedNodeId, 'new-shape');
    expect(find.byKey(const Key('layer-new-shape')), findsOneWidget);

    await tester.tap(find.byKey(const Key('mobile-tool-move')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('movement-pad')), findsOneWidget);
    await tester.tap(find.byKey(const Key('mobile-tool-size')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('inspector-node-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-node-button')));
    await tester.pumpAndSettle();
    expect(controller.document.nodeById('new-shape'), isNull);
    expect(controller.canUndo, isTrue);
  });

  testWidgets('exports SVG from the document menu and reports the file', (
    tester,
  ) async {
    final exporter = _WidgetExportService();
    final controller = EditorController(exportService: exporter);
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    await tester.tap(find.byKey(const Key('project-actions-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exportar SVG'));
    await tester.pumpAndSettle();

    expect(exporter.format, DocumentExportFormat.svg);
    expect(
      find.text('SVG exportado: C:\\Exports\\vectory.svg'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('export-status')), findsNothing);
  });

  testWidgets('commits inspector fields once and keeps them undoable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    final xField = find.byKey(const Key('inspector-x-field'));
    await tester.enterText(xField, '245,5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(controller.selectedNode!.position.x, 245.5);
    expect(controller.document.revision, 1);

    controller.undo();
    await tester.pump();
    expect(controller.selectedNode!.position.x, 190);
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: xField, matching: find.byType(TextField)),
          )
          .controller
          ?.text,
      '190',
    );

    controller.selectNode('text-1');
    await tester.pump();
    await tester.tap(find.byKey(const Key('desktop-tool-text')));
    await tester.pumpAndSettle();
    final textField = find.byKey(const PageStorageKey('inspector-text-field'));
    await tester.enterText(textField, 'Texto desde inspector');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      (controller.selectedNode! as TextNode).text,
      'Texto desde inspector',
    );

    await tester.tap(find.byKey(const Key('desktop-tool-size')));
    await tester.pumpAndSettle();
    final widthField = find.byKey(const Key('inspector-width-field'));
    await tester.enterText(widthField, '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(controller.selectedNode!.size.width, .01);
    expect(find.text('Introduce un valor válido'), findsNothing);
  });

  testWidgets('places the collapsible layers panel left of the canvas', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const VectoryApp());

    final panel = find.byKey(const Key('persistent-layers-panel'));
    final viewport = find.byKey(const Key('editor-viewport'));
    expect(panel, findsOneWidget);
    expect(tester.getTopLeft(panel).dx, tester.getTopLeft(viewport).dx);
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
    expect(
      painter.geometry.offset.dx,
      greaterThan(tester.getSize(panel).width),
    );

    await tester.tap(find.byKey(const Key('layers-button')));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(panel).right,
      lessThanOrEqualTo(tester.getRect(viewport).left + 1),
    );

    await tester.tap(find.byKey(const Key('layers-button')));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
  });

  testWidgets('inspector visibility and desktop canvas modes are independent', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    final viewport = find.byKey(const Key('editor-viewport'));
    final initialWidth = tester.getSize(viewport).width;
    final initialRevision = controller.document.revision;
    expect(find.byKey(const Key('inspector-x-field')), findsOneWidget);

    await tester.tap(find.byKey(const Key('desktop-tool-move')));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const Key('desktop-inspector-panel'))).left,
      greaterThanOrEqualTo(tester.getRect(viewport).right),
    );
    expect(tester.getSize(viewport).width, initialWidth);
    expect(controller.selectedNodeId, 'shape-1');
    expect(controller.document.revision, initialRevision);

    await tester.tap(find.byKey(const Key('desktop-tool-style')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('canvas-edit-fill')), findsOneWidget);
    expect(find.byKey(const Key('inspector-color-field')), findsOneWidget);
    expect(find.byKey(const Key('inspector-x-field')), findsNothing);
    await tester.tap(find.byKey(const Key('desktop-tool-style')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector-color-field')), findsNothing);
    await tester.tap(find.byKey(const Key('desktop-tool-style')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector-color-field')), findsOneWidget);
    expect(controller.document.revision, initialRevision);
  });

  testWidgets('desktop creation dock uses real undoable commands', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController(nodeIdGenerator: () => 'dock-shape');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    await tester.tap(find.byKey(const Key('create-rectangle-button')));
    await tester.pump();
    expect(controller.selectedNodeId, 'dock-shape');
    expect(controller.document.nodeById('dock-shape'), isA<RectangleNode>());
    expect(controller.canUndo, isTrue);

    final revision = controller.document.revision;
    await tester.tap(find.byKey(const Key('cursor-button')));
    await tester.pump();
    expect(controller.selectedNodeId, isNull);
    expect(controller.document.revision, revision);
  });

  testWidgets('layers width is keyboard-resizable and stays bounded', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    final panel = find.byKey(const Key('persistent-layers-panel'));
    final initialWidth = tester.getSize(panel).width;
    await tester.tap(find.byKey(const Key('layers-resize-handle')));
    await tester.pump();
    expect(
      tester.binding.focusManager.primaryFocus?.debugLabel,
      'Layers resize',
    );
    expect(
      Focus.of(tester.element(find.byKey(const Key('layers-resize-handle'))))
          .hasFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.getSize(panel).width, initialWidth + 8);
    expect(controller.document.revision, 0);
  });

  testWidgets('mobile inspector collapses independently of the canvas mode', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    final initialRevision = controller.document.revision;

    await tester.tap(find.byKey(const Key('mobile-tool-size')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector-width-field')), findsOneWidget);

    await tester.tap(find.byKey(const Key('mobile-tool-size')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector-width-field')), findsNothing);
    expect(find.byKey(const Key('editor-viewport')), findsOneWidget);
    expect(controller.selectedNodeId, 'shape-1');
    expect(controller.document.revision, initialRevision);

    await tester.tap(find.byKey(const Key('layers-button')));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mobile-layers-panel')), findsNothing);
    expect(find.byKey(const Key('desktop-inspector-panel')), findsOneWidget);
    tester.view.physicalSize = const Size(393, 852);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const Key('mobile-layers-panel'))).dx,
      lessThan(0),
    );
  });

  testWidgets('Windows controls disappear at mobile preview width', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const VectoryApp());

    expect(find.byKey(const Key('window-minimize-button')), findsOneWidget);
    expect(find.byKey(const Key('window-maximize-button')), findsOneWidget);
    expect(find.byKey(const Key('window-close-button')), findsOneWidget);

    tester.view.physicalSize = const Size(393, 852);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('window-minimize-button')), findsNothing);
    expect(find.byKey(const Key('window-maximize-button')), findsNothing);
    expect(find.byKey(const Key('window-close-button')), findsNothing);
    expect(find.byKey(const Key('active-document-tab')), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Ctrl+S saves from the workspace without opening a menu', (
    tester,
  ) async {
    final controller = EditorController(documentStore: _WidgetStore());
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(controller.hasUnsavedChanges, isFalse);
    expect(find.byKey(const Key('unsaved-indicator')), findsNothing);
  });

  testWidgets('custom close asks before discarding unsaved work', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final controller = EditorController(documentStore: _WidgetStore());
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));

    await tester.tap(find.byKey(const Key('window-close-button')));
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);
    expect(find.text('Guardar y cerrar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(controller.hasUnsavedChanges, isTrue);
    debugDefaultTargetPlatformOverride = null;
  });
}

final class _WidgetStore implements DocumentStore {
  @override
  Future<StoredDocument?> load() async {
    return StoredDocument(
      document: VectoryDocument.sample(),
      source: StoredDocumentSource.primary,
    );
  }

  @override
  Future<void> save(VectoryDocument document) async {}
}

final class _WidgetExportService implements DocumentExportService {
  DocumentExportFormat? format;

  @override
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  ) async {
    this.format = format;
    return DocumentExportResult(
      format: format,
      path: r'C:\Exports\vectory.svg',
      locationLabel: 'Descargas/Vectory',
      usedFallbackLocation: false,
    );
  }
}
