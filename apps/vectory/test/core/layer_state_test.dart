import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  const codec = DocumentCodec();
  final sample = VectoryDocument.sample();
  final shape = sample.nodeById('shape-1')!;
  final text = sample.nodeById('text-1')!;

  VectoryDocument grouped({bool visible = true, bool locked = false}) =>
      VectoryDocument(
        id: 'layers',
        revision: 0,
        artboards: [
          Artboard(
            id: 'artboard',
            name: 'Capas',
            size: const Size2(800, 600),
            background: const ArgbColor(0xffffffff),
            nodes: [
              GroupNode(
                id: 'group',
                name: 'Grupo',
                visible: visible,
                locked: locked,
                children: [
                  GroupNode(
                    id: 'nested',
                    name: 'Anidado',
                    children: [shape, text],
                  ),
                ],
              ),
            ],
          ),
        ],
      );

  test('layer flags survive copies and participate in node identity', () {
    for (final node in [
      shape,
      text,
      GroupNode(id: 'g', name: 'Grupo', children: [shape]),
    ]) {
      final restricted = node.withLayerState(visible: false, locked: true);
      expect(restricted, isNot(node));
      expect(restricted.movedTo(const Vec2(10, 10)).visible, isFalse);
      expect(restricted.movedTo(const Vec2(10, 10)).locked, isTrue);
      expect(restricted.withLayerState(visible: true, locked: false), node);
    }
  });

  test('groups restrict descendants without overwriting local flags', () {
    final document = grouped(visible: false, locked: true);
    final board = document.activeArtboard;
    expect(board.layerStateOf('shape-1'), (visible: false, locked: true));
    expect(board.layerStateOf('nested'), (visible: false, locked: true));
    expect(board.layerStateOf('missing'), isNull);
    expect(document.nodeById('shape-1')!.visible, isTrue);
    expect(document.nodeById('shape-1')!.locked, isFalse);
    expect(board.hitTest(const Vec2(300, 280)), isNull);
    final restored = document.replaceNode(
      document.nodeById('group')!.withLayerState(visible: true, locked: false),
    );
    expect(restored.activeArtboard.hitTest(const Vec2(300, 280))?.id, 'text-1');
  });

  test(
    'hit testing skips restricted top layers and reaches an eligible sibling',
    () {
      for (final restricted in [
        text.withLayerState(visible: false),
        text.withLayerState(locked: true),
      ]) {
        final document = sample.replaceNode(restricted);
        expect(
          document.activeArtboard.hitTest(const Vec2(300, 280))?.id,
          'shape-1',
        );
      }
    },
  );

  test('version 3 round trip preserves flags at every tree depth', () {
    var document = grouped(visible: false, locked: true);
    document = document.replaceNode(
      text.withLayerState(visible: false, locked: true),
    );
    final encoded = codec.encode(document);
    expect(
      jsonDecode(encoded),
      containsPair('formatVersion', VectoryDocument.currentFormatVersion),
    );
    expect(codec.decode(encoded), document);
  });

  test(
    'version 2 migrates defaults without changing geometry or hierarchy',
    () {
      final document = grouped();
      final json = jsonDecode(codec.encode(document)) as Map<String, dynamic>;
      json['formatVersion'] = 2;
      void strip(List<dynamic> nodes) {
        for (final node in nodes.cast<Map<String, dynamic>>()) {
          node.remove('visible');
          node.remove('locked');
          if (node['children'] case final List<dynamic> children) {
            strip(children);
          }
        }
      }

      strip((json['artboards'] as List).single['nodes'] as List);
      expect(codec.decode(jsonEncode(json)), document);
    },
  );

  test('version 3 rejects invalid and missing booleans', () {
    for (final flag in ['visible', 'locked']) {
      for (final invalid in ['false', 0, null]) {
        final json = jsonDecode(codec.encode(sample)) as Map<String, dynamic>;
        (json['artboards'] as List).single['nodes'][0][flag] = invalid;
        expect(() => codec.decode(jsonEncode(json)), throwsFormatException);
      }
    }
  });

  test('SVG omits hidden subtrees but exports locked visible content', () {
    final hidden = const SvgDocumentEncoder().encode(
      grouped(visible: false).activeArtboard,
    );
    expect(hidden, isNot(contains('id="group"')));
    expect(hidden, isNot(contains('id="shape-1"')));
    final locked = const SvgDocumentEncoder().encode(
      grouped(locked: true).activeArtboard,
    );
    expect(locked, contains('id="shape-1"'));
    expect(locked, contains('id="text-1"'));
    final hiddenChild = sample.replaceNode(text.withLayerState(visible: false));
    expect(
      const SvgDocumentEncoder().encode(hiddenChild.activeArtboard),
      isNot(contains('id="text-1"')),
    );
  });
}
