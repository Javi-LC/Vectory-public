import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/document_export.dart';
import 'package:vectory/src/core/model/glass_material.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  final sample = VectoryDocument.sample();
  for (final node in <DocumentNode>[
    sample.nodeById('shape-1')!,
    sample.nodeById('text-1')!,
    const ShapeNode(
      id: 'shape-1',
      name: 'Star',
      position: Vec2(30, 30),
      size: Size2(80, 80),
      kind: ShapeKind.star,
      fill: ArgbColor(0xff223344),
    ),
  ]) {
    test(
      '${node.runtimeType} preview commits once and restores through history',
      () {
        final gradient = FillGradient(
          kind: GradientKind.linear,
          stops: const [
            GradientStop(0, ArgbColor(0xffff0000)),
            GradientStop(1, ArgbColor(0xff0000ff)),
          ],
        );
        final before = withBorders(withGradient(node, gradient), [
          NodeBorder(),
        ]);
        final original = sample.replaceNode(before, incrementRevision: false);
        final controller = EditorController(initialDocument: original)
          ..selectNode(node.id);
        addTearDown(controller.dispose);
        expect(controller.beginGlassEdit(), isTrue);
        controller.previewGlass(GlassMaterial.clear);
        controller.previewGlass(GlassMaterial.regular);
        controller.previewColor(const ArgbColor(0xff010203));
        controller.previewBorder(null);
        controller.endBorderEdit();
        expect(controller.isEditingGlass, isTrue);
        expect(controller.isEditingAppearance, isTrue);
        expect(controller.document.revision, original.revision);
        expect(controller.canUndo, isFalse);
        expect(
          controller.selectedNode,
          withGlass(before, GlassMaterial.regular),
        );
        controller.endGlassEdit();
        final committed = controller.selectedNode!;
        expect(controller.isEditingGlass, isFalse);
        expect(controller.document.revision, original.revision + 1);
        expect(
          const DocumentCodec().decode(controller.encodeDocument()),
          controller.document,
        );
        controller.undo();
        expect(controller.selectedNode, before);
        expect(controller.canUndo, isFalse);
        controller.redo();
        expect(controller.selectedNode, committed);
        expect(controller.updateSelectedGlass(null), isTrue);
        expect(controller.selectedNode, before);
        controller.undo();
        expect(controller.selectedNode, committed);
      },
    );
  }

  test('cancel and unchanged confirmation preserve snapshot and redo', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    controller.updateSelectedGlass(GlassMaterial.regular);
    controller.undo();
    final original = controller.document;
    controller.beginGlassEdit();
    controller.previewGlass(GlassMaterial.clear);
    controller.cancelDrag();
    expect(controller.document, same(original));
    expect(controller.canRedo, isTrue);
    controller.beginGlassEdit();
    controller.previewGlass(GlassMaterial.regular);
    controller.previewGlass(null);
    controller.endGlassEdit();
    expect(controller.document, same(original));
    expect(controller.canRedo, isTrue);
    controller.beginGlassEdit();
    controller.previewGlass(GlassMaterial.clear);
    controller.selectNode('text-1');
    controller.endGlassEdit();
    expect(controller.document, same(original));
    expect(controller.isEditingGlass, isFalse);
    expect(controller.canRedo, isTrue);
  });

  test('missing, group, hidden and locked selections reject glass edits', () {
    final controller = EditorController();
    addTearDown(controller.dispose);
    expect(controller.beginGlassEdit(), isFalse);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isFalse);
    controller.selectNode('shape-1');
    controller.setNodeLocked('shape-1', true);
    final locked = controller.document;
    expect(controller.beginGlassEdit(), isFalse);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isFalse);
    expect(controller.document, same(locked));
    controller.setNodeLocked('shape-1', false);
    controller.setNodeVisible('shape-1', false);
    expect(controller.beginGlassEdit(), isFalse);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isFalse);
    controller.addGroup();
    expect(controller.beginGlassEdit(), isFalse);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isFalse);
  });

  test('ancestor lock and visibility block glass on nested leaves', () {
    final child = sample.nodeById('shape-1')!;
    final grouped = sample
        .removeNode(artboardId: 'artboard-1', nodeId: child.id)
        .insertNode(
          artboardId: 'artboard-1',
          node: GroupNode(id: 'group', name: 'Group', children: [child]),
        );
    final controller = EditorController(initialDocument: grouped)
      ..selectNode(child.id);
    addTearDown(controller.dispose);
    controller.setNodeLocked('group', true);
    expect(controller.beginGlassEdit(), isFalse);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isFalse);
    controller.setNodeLocked('group', false);
    controller.setNodeVisible('group', false);
    expect(controller.beginGlassEdit(), isFalse);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isFalse);
    controller.setNodeVisible('group', true);
    expect(controller.updateSelectedGlass(GlassMaterial.regular), isTrue);
  });

  test(
    'save and export wait for confirmation and reopen retains glass',
    () async {
      final store = _Store();
      final exporter = _Exporter();
      final controller = EditorController(
        documentStore: store,
        exportService: exporter,
      )..selectNode('shape-1');
      addTearDown(controller.dispose);
      expect(controller.beginGlassEdit(), isTrue);
      controller.previewGlass(GlassMaterial.clear);
      expect(await controller.saveToStore(), isFalse);
      expect(await controller.exportDocument(DocumentExportFormat.png), isNull);
      expect(store.source, isNull);
      expect(exporter.document, isNull);
      expect(controller.updateSelectedGlass(null), isFalse);
      expect(controller.setNodeLocked('shape-1', true), isFalse);
      controller.endGlassEdit();
      expect(await controller.saveToStore(), isTrue);
      expect(
        await controller.exportDocument(DocumentExportFormat.png),
        isNotNull,
      );
      expect(exporter.document, controller.document);
      final reopened = EditorController(documentStore: store);
      addTearDown(reopened.dispose);
      expect(await reopened.loadFromStore(discardUnsavedChanges: true), isTrue);
      expect(reopened.document.nodeById('shape-1')!.glass, GlassMaterial.clear);
    },
  );
}

final class _Store implements DocumentStore {
  String? source;
  @override
  Future<void> save(VectoryDocument document) async {
    source = const DocumentCodec().encode(document);
  }

  @override
  Future<StoredDocument?> load() async => source == null
      ? null
      : StoredDocument(
          document: const DocumentCodec().decode(source!),
          source: StoredDocumentSource.primary,
        );
}

final class _Exporter implements DocumentExportService {
  VectoryDocument? document;
  @override
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  ) async {
    this.document = document;
    return DocumentExportResult(
      format: format,
      path: 'preview.png',
      locationLabel: 'test',
      usedFallbackLocation: false,
    );
  }
}
