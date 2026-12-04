import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  test(
    'editing or deleting one border retains all others and forms one undo step',
    () {
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      final first = NodeBorder(color: const ArgbColor(0xffff0000));
      final second = NodeBorder(
        color: const ArgbColor(0xff00ff00),
        alignment: BorderAlignment.outside,
      );
      controller.updateSelectedBorders([first, second]);
      final before = controller.document;
      controller.beginBorderEdit();
      for (final width in [2.0, 6.0, 12.0]) {
        controller.previewBorders([
          first,
          second.copyWith(widths: BorderWidths.all(width)),
        ]);
      }
      expect(controller.document.revision, before.revision);
      controller.endBorderEdit();
      expect(bordersOf(controller.selectedNode!).first, first);
      expect(bordersOf(controller.selectedNode!).last.widths.top, 12);
      expect(controller.document.revision, before.revision + 1);
      final edited = controller.document;
      expect(const DocumentCodec().decode(controller.encodeDocument()), edited);
      controller.undo();
      expect(
        controller.document.nodeById('shape-1'),
        before.nodeById('shape-1'),
      );
      controller.redo();
      controller.beginBorderEdit();
      controller.previewBorders([bordersOf(controller.selectedNode!).last]);
      controller.endBorderEdit();
      expect(bordersOf(controller.selectedNode!).length, 1);
      expect(bordersOf(controller.selectedNode!).single.widths.top, 12);
      controller.undo();
      expect(
        controller.document.nodeById('shape-1'),
        edited.nodeById('shape-1'),
      );
    },
  );
  test(
    'cancelling a new layer preserves the exact stack and redo snapshot',
    () {
      final controller = EditorController()..selectNode('text-1');
      addTearDown(controller.dispose);
      final glyph = NodeBorder(textTarget: TextBorderTarget.glyphs);
      controller.updateSelectedBorders([glyph]);
      controller.undo();
      final original = controller.document;
      controller.beginBorderEdit();
      controller.previewBorders([
        glyph,
        glyph.copyWith(alignment: BorderAlignment.outside),
      ]);
      controller.cancelDrag();
      expect(controller.document, same(original));
      expect(controller.canRedo, isTrue);
      controller.redo();
      expect(bordersOf(controller.selectedNode!), [glyph]);
    },
  );
}
