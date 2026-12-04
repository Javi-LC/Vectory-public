import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('artboard replacement is atomic and skips protected groups', () {
    final source = VectoryDocument.sample();
    final sample = source.nodeById('text-1')! as TextNode;
    final board = Artboard(
      id: 'board',
      name: 'Board',
      size: const Size2(200, 200),
      background: const ArgbColor(0),
      nodes: [
        sample,
        sample.copyWith(id: 'second'),
        GroupNode(
          id: 'protected',
          name: 'Protected',
          locked: true,
          children: [sample.copyWith(id: 'locked')],
        ),
        sample.copyWith(id: 'hidden', visible: false),
      ],
    );
    final controller = EditorController(
      initialDocument: VectoryDocument(
        id: 'doc',
        revision: 0,
        artboards: [board],
      ),
    )..selectNode(sample.id);
    addTearDown(controller.dispose);

    expect(controller.countTextMatches(sample.text, wholeArtboard: false), 1);
    expect(controller.countTextMatches(sample.text, wholeArtboard: true), 2);
    expect(
      controller.replaceTextMatches(sample.text, 'A\nB', wholeArtboard: true),
      isTrue,
    );
    expect(controller.document.revision, 1);
    expect(
      controller.document.nodeById('second'),
      isA<TextNode>()
          .having((node) => node.text, 'text', 'A\nB')
          .having((node) => node.format, 'format', const TextBlockFormat()),
    );
    expect(
      controller.document.nodeById('locked'),
      sample.copyWith(id: 'locked'),
    );
    expect(
      controller.document.nodeById('hidden'),
      sample.copyWith(id: 'hidden', visible: false),
    );
    controller.undo();
    expect(controller.document.activeArtboard.nodes, board.nodes);
  });

  test('block format persists, copies and undoes as an atomic operation', () {
    final controller = EditorController()..selectNode('text-1');
    addTearDown(controller.dispose);
    final before = controller.selectedNode as TextNode;
    const format = TextBlockFormat(
      alignment: TextBlockAlignment.center,
      verticalAlignment: TextBlockVerticalAlignment.bottom,
      padding: 5,
      lineHeight: 1.6,
      paragraphSpacing: 4,
      weight: 500,
      underline: true,
      list: TextBlockList.numbers,
    );

    expect(controller.updateSelectedTextFormat(format, fontSize: 24), isTrue);
    final after = controller.selectedNode as TextNode;
    expect(after.format, format);
    expect(after.fontSize, 24);
    final data = encodeTextStyle(after);
    expect(decodeTextStyle(data), (fontSize: 24.0, format: format));
    expect(
      () => decodeTextStyle('ordinary clipboard text'),
      throwsFormatException,
    );
    const codec = DocumentCodec();
    expect(
      codec.decode(codec.encode(controller.document)),
      controller.document,
    );
    expect(
      () =>
          const SvgDocumentEncoder().encode(controller.document.activeArtboard),
      throwsFormatException,
    );
    controller.undo();
    expect(controller.selectedNode, before);
    controller.redo();
    expect(controller.selectedNode, after);
    expect(
      controller.updateSelectedTextFormat(format.copyWith(lineHeight: 0)),
      isFalse,
    );
    expect(controller.selectedNode, after);
  });

  test('PNG places and clips formatted paragraphs to the inner box', () async {
    const node = TextNode(
      id: 'text',
      name: 'Text',
      position: Vec2(10, 10),
      size: Size2(80, 45),
      text: 'HH\nHH\nHH\nHH',
      color: ArgbColor(0xff000000),
      fontSize: 16,
      format: TextBlockFormat(
        alignment: TextBlockAlignment.right,
        padding: 5,
        lineHeight: 1,
      ),
    );
    final artboard = Artboard(
      id: 'board',
      name: 'Board',
      size: const Size2(100, 100),
      background: const ArgbColor(0),
      nodes: const [node],
    );
    final png = await const FlutterPngDocumentEncoder().encode(artboard);
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    addTearDown(codec.dispose);
    addTearDown(image.dispose);
    final rgba = (await image.toByteData())!;
    final visible = <(int, int)>[
      for (var y = 0; y < 100; y++)
        for (var x = 0; x < 100; x++)
          if (rgba.getUint8((y * 100 + x) * 4 + 3) > 0) (x, y),
    ];

    expect(visible.where((pixel) => pixel.$2 >= 31), isNotEmpty);
    expect(visible.every((pixel) => pixel.$1 >= 45 && pixel.$1 < 85), isTrue);
    expect(visible.every((pixel) => pixel.$2 >= 15 && pixel.$2 < 50), isTrue);
  });
}
