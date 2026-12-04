import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  for (final node in <DocumentNode>[
    VectoryDocument.sample().nodeById('shape-1')!,
    VectoryDocument.sample().nodeById('text-1')!,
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
      'border preview on ${node.runtimeType} preserves fill and commits once',
      () {
        final fill = FillGradient(
          kind: GradientKind.linear,
          stops: const [
            GradientStop(0, ArgbColor(0xffff0000)),
            GradientStop(1, ArgbColor(0xff0000ff)),
          ],
        );
        final original = VectoryDocument.sample().replaceNode(
          withGradient(node, fill),
          incrementRevision: false,
        );
        final controller = EditorController(initialDocument: original)
          ..selectNode(node.id);
        addTearDown(controller.dispose);
        final border = NodeBorder(
          widths: const BorderWidths.all(8),
          style: BorderLineStyle.dotted,
          alignment: BorderAlignment.outside,
        );
        expect(controller.beginBorderEdit(), isTrue);
        controller.previewBorder(NodeBorder());
        controller.previewBorder(border);
        controller.previewColor(const ArgbColor(0xff123456));
        controller.previewOpacity(.5);
        controller.endColorEdit();
        expect(controller.isEditingBorder, isTrue);
        expect(controller.isEditingAppearance, isTrue);
        expect(gradientOf(controller.selectedNode!), fill);
        expect(controller.document.revision, original.revision);
        expect(controller.canUndo, isFalse);
        controller.endBorderEdit();
        final after = controller.selectedNode;
        expect(borderOf(after!), border);
        expect(controller.document.revision, original.revision + 1);
        expect(
          const DocumentCodec().decode(controller.encodeDocument()),
          controller.document,
        );
        controller.undo();
        expect(controller.selectedNode, original.nodeById(node.id));
        expect(controller.canUndo, isFalse);
        controller.redo();
        expect(controller.selectedNode, after);
        controller.updateSelectedBorder(null);
        expect(borderOf(controller.selectedNode!), isNull);
        controller.undo();
        expect(controller.selectedNode, after);
      },
    );
  }
  test(
    'cancel, unchanged apply and selection invalidation keep snapshot and redo',
    () {
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      controller.updateSelectedBorder(NodeBorder());
      controller.undo();
      final original = controller.document;
      controller.beginBorderEdit();
      controller.previewBorder(NodeBorder(widths: const BorderWidths.all(12)));
      controller.cancelDrag();
      expect(controller.document, same(original));
      expect(controller.canRedo, isTrue);
      controller.beginBorderEdit();
      controller.previewBorder(NodeBorder());
      controller.previewBorder(null);
      controller.endBorderEdit();
      expect(controller.document, same(original));
      expect(controller.canRedo, isTrue);
      controller.beginBorderEdit();
      controller.previewBorder(NodeBorder());
      controller.selectNode('text-1');
      controller.endBorderEdit();
      expect(controller.document, same(original));
      expect(controller.isEditingBorder, isFalse);
      controller.setNodeLocked('text-1', true);
      expect(controller.beginBorderEdit(), isFalse);
      controller.addGroup();
      expect(controller.beginBorderEdit(), isFalse);
    },
  );
  test(
    'saving waits for confirmation and reopened borders retain separate sides',
    () async {
      final store = _Store();
      final controller = EditorController(documentStore: store)
        ..selectNode('shape-1');
      addTearDown(controller.dispose);
      final border = NodeBorder(
        color: const ArgbColor(0x80abc123),
        widths: const BorderWidths(top: 2, right: 6, bottom: 0, left: 4),
        style: BorderLineStyle.dashed,
      );
      controller.beginBorderEdit();
      controller.previewBorder(border);
      expect(await controller.saveToStore(), isFalse);
      expect(store.source, isNull);
      controller.endBorderEdit();
      expect(await controller.saveToStore(), isTrue);
      final reopened = EditorController(documentStore: store);
      addTearDown(reopened.dispose);
      expect(await reopened.loadFromStore(discardUnsavedChanges: true), isTrue);
      expect(borderOf(reopened.document.nodeById('shape-1')!), border);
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
