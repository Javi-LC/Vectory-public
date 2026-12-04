import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/document_export.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  test('drag previews without history and commits one reversible command', () {
    final controller = EditorController();
    addTearDown(controller.dispose);

    controller.beginDrag(const Vec2(200, 180));
    controller.updateDrag(const Vec2(250, 230), bypassSnapping: true);

    expect(controller.selectedNodeId, 'shape-1');
    expect(
      controller.document.nodeById('shape-1')!.position,
      const Vec2(240, 220),
    );
    expect(controller.document.revision, 0);
    expect(controller.canUndo, isFalse);

    controller.endDrag();
    expect(controller.document.revision, 1);
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(
      controller.document.nodeById('shape-1')!.position,
      const Vec2(190, 170),
    );
    expect(controller.canRedo, isTrue);
  });

  test('restoring a serialized document resets session history', () {
    final controller = EditorController();
    addTearDown(controller.dispose);
    controller.beginDrag(const Vec2(200, 180));
    controller.updateDrag(const Vec2(210, 190));
    controller.endDrag();
    final before = controller.document;

    controller.verifyRoundTrip();

    expect(controller.document, before);
    expect(controller.selectedNodeId, isNull);
    expect(controller.canUndo, isFalse);
    expect(controller.canRedo, isFalse);
  });

  test('saves and loads through the persistence port', () async {
    final store = _MemoryDocumentStore();
    final controller = EditorController(documentStore: store);
    addTearDown(controller.dispose);

    expect(await controller.saveToStore(), isTrue);
    expect(controller.persistencePhase, PersistencePhase.saved);
    expect(store.saved?.revision, 0);

    controller.beginDrag(const Vec2(200, 180));
    controller.updateDrag(const Vec2(250, 230));
    controller.endDrag();
    expect(controller.document.revision, 1);

    expect(await controller.loadFromStore(), isFalse);
    expect(controller.persistencePhase, PersistencePhase.confirmationRequired);
    expect(await controller.loadFromStore(discardUnsavedChanges: true), isTrue);
    expect(controller.document.revision, 0);
    expect(controller.canUndo, isFalse);
  });

  test('repairs a recovered copy and exposes its origin', () async {
    final store = _MemoryDocumentStore(
      nextLoad: StoredDocument(
        document: VectoryDocument.sample(),
        source: StoredDocumentSource.backup,
      ),
    );
    final controller = EditorController(documentStore: store);
    addTearDown(controller.dispose);

    expect(await controller.loadFromStore(discardUnsavedChanges: true), isTrue);

    expect(controller.persistencePhase, PersistencePhase.recovered);
    expect(controller.persistenceMessage, contains('copia de respaldo'));
    expect(store.saveCount, 1);
  });

  test('keeps the editor usable when persistence fails', () async {
    final store = _MemoryDocumentStore(saveError: StateError('disk full'));
    final controller = EditorController(documentStore: store);
    addTearDown(controller.dispose);

    expect(await controller.saveToStore(), isFalse);
    expect(controller.persistencePhase, PersistencePhase.failed);
    expect(controller.persistenceMessage, contains('disk full'));
    expect(controller.document, VectoryDocument.sample());
  });

  test('creates, selects, deletes, and restores nodes through commands', () {
    var sequence = 0;
    final controller = EditorController(
      nodeIdGenerator: () => 'generated-${++sequence}',
    );
    addTearDown(controller.dispose);

    controller.addRectangle();
    expect(controller.selectedNodeId, 'generated-1');
    expect(controller.selectedNode, isA<RectangleNode>());
    expect(controller.document.activeArtboard.nodes.last.id, 'generated-1');

    controller.addText();
    expect(controller.selectedNodeId, 'generated-2');
    expect(controller.selectedNode, isA<TextNode>());
    expect(controller.document.revision, 2);

    controller.deleteSelectedNode();
    expect(controller.document.nodeById('generated-2'), isNull);
    expect(controller.selectedNodeId, isNull);

    controller.undo();
    expect(controller.document.activeArtboard.nodes.last.id, 'generated-2');
    controller.undo();
    expect(controller.document.nodeById('generated-2'), isNull);
    controller.redo();
    expect(controller.document.activeArtboard.nodes.last.id, 'generated-2');
  });

  test('selectNode validates layer selections', () {
    final controller = EditorController();
    addTearDown(controller.dispose);

    controller.selectNode('text-1');
    expect(controller.selectedNode?.name, 'Título');
    controller.selectNode(null);
    expect(controller.selectedNode, isNull);
    expect(() => controller.selectNode('missing'), throwsStateError);
  });

  test(
    'exports an immutable document snapshot and reports its destination',
    () async {
      final exporter = _MemoryExportService();
      final controller = EditorController(exportService: exporter);
      addTearDown(controller.dispose);

      final result = await controller.exportDocument(DocumentExportFormat.svg);

      expect(result?.path, '/exports/document.svg');
      expect(exporter.document, controller.document);
      expect(exporter.format, DocumentExportFormat.svg);
      expect(controller.exportPhase, ExportPhase.completed);
      expect(controller.exportMessage, contains('Descargas/Vectory'));
    },
  );

  test('keeps editing available after an export failure', () async {
    final controller = EditorController(
      exportService: _MemoryExportService(error: StateError('no space')),
    );
    addTearDown(controller.dispose);

    expect(await controller.exportDocument(DocumentExportFormat.png), isNull);
    expect(controller.exportPhase, ExportPhase.failed);
    expect(controller.exportMessage, contains('no space'));

    controller.addRectangle();
    expect(controller.selectedNode, isA<RectangleNode>());
  });

  test('edits rectangle properties as reversible commands', () {
    final controller = EditorController();
    addTearDown(controller.dispose);
    controller.selectNode('shape-1');

    expect(controller.updateSelectedPosition(x: 25, y: 35), isTrue);
    expect(controller.updateSelectedSize(width: 280, height: 140), isTrue);
    expect(controller.updateSelectedColor(const ArgbColor(0xff123456)), isTrue);
    expect(controller.updateSelectedCornerRadius(10), isTrue);

    final edited = controller.selectedNode! as RectangleNode;
    expect(edited.position, const Vec2(25, 35));
    expect(edited.size, const Size2(280, 140));
    expect(edited.fill, const ArgbColor(0xff123456));
    expect(edited.cornerRadius, 10);
    expect(controller.document.revision, 4);

    controller.undo();
    expect((controller.selectedNode! as RectangleNode).cornerRadius, 32);
    controller.redo();
    expect((controller.selectedNode! as RectangleNode).cornerRadius, 10);
  });

  test('edits text content and rejects invalid inspector values', () {
    final controller = EditorController();
    addTearDown(controller.dispose);
    controller.selectNode('text-1');

    expect(controller.updateSelectedText('Título editado'), isTrue);
    expect(controller.updateSelectedFontSize(38), isTrue);
    expect(controller.updateSelectedSize(width: 0), isFalse);
    expect(controller.updateSelectedFontSize(double.nan), isFalse);

    final edited = controller.selectedNode! as TextNode;
    expect(edited.text, 'Título editado');
    expect(edited.fontSize, 38);
    expect(controller.document.revision, 2);
  });

  test('creates groups and makes nested layer moves reversible', () {
    final controller = EditorController(nodeIdGenerator: () => 'new-group');
    addTearDown(controller.dispose);

    controller.addGroup();
    expect(controller.selectedNode, isA<GroupNode>());
    expect(controller.moveLayerIntoGroup('text-1', 'new-group'), isTrue);
    expect(controller.document.locateNode('text-1')?.parentNodeId, 'new-group');
    expect(controller.selectedNodeId, 'text-1');

    controller.undo();
    expect(controller.document.locateNode('text-1')?.parentNodeId, isNull);
    expect(controller.document.activeArtboard.nodes.last.id, 'new-group');

    controller.redo();
    expect(controller.document.locateNode('text-1')?.parentNodeId, 'new-group');
  });

  test('canvas alignment uses rotated bounds and remains undoable', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    controller.updateSelectedRotationDegrees(35);
    final before = controller.selectedNode!;

    expect(controller.alignSelectedToCanvas(CanvasAlignment.left), isTrue);
    expect(controller.selectedNode!.worldBounds.left, closeTo(0, 1e-9));
    expect(controller.selectedNode!.position.y, before.position.y);
    expect(controller.selectedNode!.rotationRadians, before.rotationRadians);

    expect(controller.alignSelectedToCanvas(CanvasAlignment.centerY), isTrue);
    final bounds = controller.selectedNode!.worldBounds;
    expect(
      bounds.top + bounds.height / 2,
      closeTo(controller.document.activeArtboard.size.height / 2, 1e-9),
    );
    controller.undo();
    controller.undo();
    expect(controller.selectedNode, before);
  });

  test('aligns a multi-selection to its outer bounds in one undo step', () {
    final controller = EditorController()..selectNodes(['shape-1', 'text-1']);
    addTearDown(controller.dispose);
    final shapeBefore = controller.document.nodeById('shape-1')!;
    final textBefore = controller.document.nodeById('text-1')!;

    expect(controller.canAlignSelection, isTrue);
    expect(controller.alignSelected(CanvasAlignment.left), isTrue);
    expect(
      controller.document.nodeById('shape-1')!.worldBounds.left,
      closeTo(shapeBefore.worldBounds.left, 1e-9),
    );
    expect(
      controller.document.nodeById('text-1')!.worldBounds.left,
      closeTo(shapeBefore.worldBounds.left, 1e-9),
    );
    expect(controller.document.revision, 1);
    controller.undo();
    expect(controller.document.nodeById('shape-1'), shapeBefore);
    expect(controller.document.nodeById('text-1'), textBefore);
  });

  test('distributes three selected nodes and renames with undo', () {
    final document = VectoryDocument.sample().insertNode(
      artboardId: 'artboard-1',
      node: const RectangleNode(
        id: 'shape-2',
        name: 'Otra forma',
        position: Vec2(690, 120),
        size: Size2(40, 60),
        fill: ArgbColor(0xff222222),
        cornerRadii: CornerRadii.all(4),
      ),
    );
    final controller = EditorController(initialDocument: document)
      ..selectNodes(['text-1', 'shape-1', 'shape-2']);
    addTearDown(controller.dispose);
    final before = controller.document;

    expect(controller.canDistributeSelection, isTrue);
    expect(controller.distributeSelected(horizontally: true), isTrue);
    final sorted =
        [
            'shape-1',
            'text-1',
            'shape-2',
          ].map((id) => controller.document.nodeById(id)!.worldBounds).toList()
          ..sort((a, b) => a.left.compareTo(b.left));
    expect(
      sorted[1].left - sorted[0].right,
      closeTo(sorted[2].left - sorted[1].right, 1e-9),
    );
    expect(controller.document.revision, before.revision + 1);
    controller.undo();
    for (final id in ['shape-1', 'text-1', 'shape-2']) {
      expect(controller.document.nodeById(id), before.nodeById(id));
    }

    controller.selectNode('shape-1');
    expect(controller.renameSelected('  Cabecera  '), isTrue);
    expect(controller.selectedNode!.name, 'Cabecera');
    controller.undo();
    expect(controller.selectedNode!.name, 'Tarjeta');
  });

  test('diagonal nudge is one command and rejects nonfinite input', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final before = controller.selectedNode!;
    expect(controller.nudgeSelected(x: 1, y: -1), isTrue);
    expect(controller.document.revision, 1);
    expect(
      controller.selectedNode!.position,
      before.position + const Vec2(1, -1),
    );
    expect(controller.nudgeSelected(x: double.infinity, y: 0), isFalse);
    expect(controller.document.revision, 1);
    controller.undo();
    expect(controller.selectedNode, before);
    controller.selectNode(null);
    expect(controller.nudgeSelected(x: 1, y: 1), isFalse);
  });

  test('opacity preserves RGB and undo restores the exact stored alpha', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final before = controller.selectedNode! as RectangleNode;
    expect(controller.updateSelectedOpacity(.5), isTrue);
    final color = (controller.selectedNode! as RectangleNode).fill.value;
    expect(color >> 24, 128);
    expect(color & 0x00ffffff, before.fill.value & 0x00ffffff);
    expect(controller.updateSelectedOpacity(1.01), isFalse);
    expect(controller.updateSelectedOpacity(double.nan), isFalse);
    controller.undo();
    expect(controller.selectedNode, before);
    controller.selectNode('text-1');
    expect(controller.updateSelectedOpacity(0), isTrue);
    expect((controller.selectedNode! as TextNode).color.value >> 24, 0);
  });

  test('numeric corner edit changes one corner and preserves validation', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final before = controller.selectedNode! as RectangleNode;
    expect(
      controller.updateSelectedCornerRadius(12, corner: NodeCorner.bottomLeft),
      isTrue,
    );
    expect(
      (controller.selectedNode! as RectangleNode).cornerRadii,
      before.cornerRadii.withCorner(NodeCorner.bottomLeft, 12),
    );
    expect(
      controller.updateSelectedCornerRadius(10000, corner: NodeCorner.topLeft),
      isFalse,
    );
    expect(controller.document.revision, 1);
    controller.undo();
    expect(controller.selectedNode, before);
  });
}

final class _MemoryDocumentStore implements DocumentStore {
  _MemoryDocumentStore({this.nextLoad, this.saveError});

  StoredDocument? nextLoad;
  Object? saveError;
  VectoryDocument? saved;
  int saveCount = 0;

  @override
  Future<StoredDocument?> load() async {
    return nextLoad ??
        (saved == null
            ? null
            : StoredDocument(
                document: saved!,
                source: StoredDocumentSource.primary,
              ));
  }

  @override
  Future<void> save(VectoryDocument document) async {
    if (saveError case final error?) {
      throw error;
    }
    saveCount++;
    saved = document;
  }
}

final class _MemoryExportService implements DocumentExportService {
  _MemoryExportService({this.error});

  final Object? error;
  VectoryDocument? document;
  DocumentExportFormat? format;

  @override
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  ) async {
    if (error case final error?) {
      throw error;
    }
    this.document = document;
    this.format = format;
    return DocumentExportResult(
      format: format,
      path: '/exports/document.${format.extension}',
      locationLabel: 'Descargas/Vectory',
      usedFallbackLocation: false,
    );
  }
}
