import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  for (final node in <DocumentNode>[
    VectoryDocument.sample().nodeById('shape-1')!,
    const ShapeNode(
      id: 'shape-1',
      name: 'Star',
      position: Vec2(120, 80),
      size: Size2(100, 80),
      kind: ShapeKind.star,
      fill: ArgbColor(0x80123456),
    ),
    VectoryDocument.sample().nodeById('text-1')!,
  ]) {
    test(
      'color previews on ${node.runtimeType} commit once and round-trip exactly',
      () {
        final document = VectoryDocument.sample().replaceNode(
          node,
          incrementRevision: false,
        );
        final controller = EditorController(initialDocument: document)
          ..selectNode(node.id);
        addTearDown(controller.dispose);
        final before = controller.selectedNode;
        expect(controller.beginColorEdit(), isTrue);
        controller.previewColor(const ArgbColor(0xff123456));
        controller.previewColor(const ArgbColor(0x80445566));
        expect(controller.document.revision, document.revision);
        expect(controller.canUndo, isFalse);
        expect(controller.isEditingColor, isTrue);
        controller.endColorEdit();
        final after = controller.selectedNode;
        expect(_color(after!), const ArgbColor(0x80445566));
        expect(controller.document.revision, document.revision + 1);
        expect(after.position, before!.position);
        expect(after.size, before.size);
        final decoded = const DocumentCodec().decode(
          controller.encodeDocument(),
        );
        expect(_color(decoded.nodeById(node.id)!), const ArgbColor(0x80445566));
        final svg = const SvgDocumentEncoder().encode(decoded.activeArtboard);
        expect(svg, contains('fill="#445566" fill-opacity="0.502"'));
        controller.undo();
        expect(controller.selectedNode, before);
        expect(controller.canUndo, isFalse);
        controller.redo();
        expect(controller.selectedNode, after);
      },
    );
  }

  test(
    'cancel and unchanged apply preserve redo and the exact original snapshot',
    () {
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      controller.updateSelectedColor(const ArgbColor(0x00123456));
      controller.undo();
      final before = controller.document;
      final color = _color(controller.selectedNode!);
      expect(controller.beginColorEdit(), isTrue);
      controller.previewColor(const ArgbColor(0x01020304));
      controller.cancelDrag();
      expect(controller.document, same(before));
      expect(controller.canRedo, isTrue);
      expect(controller.canUndo, isFalse);
      controller.beginColorEdit();
      controller.previewColor(const ArgbColor(0x80445566));
      controller.previewColor(color);
      controller.endColorEdit();
      expect(controller.document, same(before));
      expect(controller.canRedo, isTrue);
      expect(controller.canUndo, isFalse);
    },
  );

  test(
    'selection changes cancel; groups and restricted layers reject editing',
    () {
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      final before = controller.document;
      controller.beginColorEdit();
      controller.previewColor(const ArgbColor(0x80123456));
      controller.selectNode('text-1');
      controller.previewColor(const ArgbColor(0xff654321));
      controller.endColorEdit();
      expect(controller.document, same(before));
      expect(controller.isEditingColor, isFalse);
      controller.setNodeLocked('text-1', true);
      expect(controller.beginColorEdit(), isFalse);
      controller.setNodeLocked('text-1', false);
      controller.setNodeVisible('text-1', false);
      expect(controller.beginColorEdit(), isFalse);
      controller.addGroup();
      expect(controller.beginColorEdit(), isFalse);
      controller.selectNode(null);
      expect(controller.beginColorEdit(), isFalse);
    },
  );

  test('color and opacity sessions cannot preview or end each other', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    controller.beginColorEdit();
    controller.previewColor(const ArgbColor(0x40123456));
    controller.previewOpacity(1);
    controller.endOpacityEdit();
    expect(controller.isEditingColor, isTrue);
    expect(_color(controller.selectedNode!), const ArgbColor(0x40123456));
    controller.endColorEdit();
    controller.beginOpacityEdit();
    controller.previewOpacity(.5);
    controller.previewColor(const ArgbColor(0xff654321));
    controller.endColorEdit();
    expect(controller.isDragging, isTrue);
    expect(_color(controller.selectedNode!), const ArgbColor(0x80123456));
    controller.endOpacityEdit();
    controller.undo();
    expect(_color(controller.selectedNode!), const ArgbColor(0x40123456));
  });

  test(
    'preview cannot be saved; confirmed color survives a store reopen',
    () async {
      final store = _MemoryStore();
      final controller = EditorController(documentStore: store)
        ..selectNode('shape-1');
      addTearDown(controller.dispose);
      expect(await controller.saveToStore(), isTrue);
      expect(controller.hasUnsavedChanges, isFalse);
      controller.beginColorEdit();
      controller.previewColor(const ArgbColor(0x00123456));
      expect(await controller.saveToStore(), isFalse);
      expect(store.writes, 1);
      controller.endColorEdit();
      expect(controller.hasUnsavedChanges, isTrue);
      expect(await controller.saveToStore(), isTrue);
      final reopened = EditorController(documentStore: store);
      addTearDown(reopened.dispose);
      expect(await reopened.loadFromStore(discardUnsavedChanges: true), isTrue);
      expect(
        _color(reopened.document.nodeById('shape-1')!),
        const ArgbColor(0x00123456),
      );
    },
  );
}

ArgbColor _color(DocumentNode node) => switch (node) {
  RectangleNode(:final fill) || ShapeNode(:final fill) => fill,
  TextNode(:final color) => color,
  _ => throw StateError('Not a colored leaf'),
};

final class _MemoryStore implements DocumentStore {
  String? encoded;
  int writes = 0;
  @override
  Future<void> save(VectoryDocument document) async {
    encoded = const DocumentCodec().encode(document);
    writes++;
  }

  @override
  Future<StoredDocument?> load() async => encoded == null
      ? null
      : StoredDocument(
          document: const DocumentCodec().decode(encoded!),
          source: StoredDocumentSource.primary,
        );
}
