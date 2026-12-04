import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  const codec = DocumentCodec();

  test('round-trip preserves the complete logical document', () {
    final original = VectoryDocument.sample();

    final encoded = codec.encode(original);
    final restored = codec.decode(encoded);

    expect(restored, original);
    expect(
      jsonDecode(encoded),
      containsPair('formatVersion', VectoryDocument.currentFormatVersion),
    );
    expect(encoded, isNot(contains('selectedNodeId')));
  });

  test('rejects unsupported format versions', () {
    final source = codec.encode(VectoryDocument.sample());
    final json = jsonDecode(source) as Map<String, Object?>;
    json['formatVersion'] = VectoryDocument.currentFormatVersion + 1;

    expect(
      () => codec.decode(jsonEncode(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects duplicate node identities', () {
    final source = codec.encode(VectoryDocument.sample());
    final json = jsonDecode(source) as Map<String, Object?>;
    final artboards = json['artboards']! as List<Object?>;
    final artboard = artboards.single! as Map<String, Object?>;
    final nodes = artboard['nodes']! as List<Object?>;
    final duplicate = Map<String, Object?>.from(
      nodes.first! as Map<String, Object?>,
    );
    nodes.add(duplicate);

    expect(
      () => codec.decode(jsonEncode(json)),
      throwsA(isA<FormatException>()),
    );
  });

  test('round-trip preserves nested groups', () {
    final sample = VectoryDocument.sample();
    final shape = sample.nodeById('shape-1')!;
    final grouped = sample
        .removeNode(artboardId: 'artboard-1', nodeId: shape.id)
        .insertNode(
          artboardId: 'artboard-1',
          node: GroupNode(
            id: 'group-1',
            name: 'Grupo principal',
            children: [shape],
          ),
        );

    final encoded = codec.encode(grouped);
    final restored = codec.decode(encoded);

    expect(restored, grouped);
    expect(restored.locateNode('shape-1')?.parentNodeId, 'group-1');
    expect(encoded, contains('"type": "group"'));
  });

  test('reads legacy version 1 documents without losing geometry', () {
    final original = VectoryDocument.sample();
    final json = jsonDecode(codec.encode(original)) as Map<String, Object?>;
    json['formatVersion'] = 1;
    final nodes = ((json['artboards'] as List).single as Map)['nodes'] as List;
    for (final value in nodes) {
      final node = value as Map;
      node.remove('visible');
      node.remove('locked');
      node.remove('rotationRadians');
      final radii = node.remove('cornerRadii');
      if (radii != null) node['cornerRadius'] = (radii as Map)['topLeft'];
    }

    expect(codec.decode(jsonEncode(json)), original);
  });

  test('persists rotation and independent corner radii', () {
    final original = VectoryDocument.sample();
    final shape = original.nodeById('shape-1')! as RectangleNode;
    final transformed = original.replaceNode(
      shape.copyWith(
        rotationRadians: 0.75,
        cornerRadii: const CornerRadii(
          topLeft: 4,
          topRight: 12,
          bottomRight: 20,
          bottomLeft: 28,
        ),
      ),
    );

    final encoded = codec.encode(transformed);
    expect(codec.decode(encoded), transformed);
    expect(encoded, contains('"rotationRadians": 0.75'));
    expect(encoded, contains('"bottomLeft": 28.0'));
  });

  test('rejects non-finite or negative transform values', () {
    final json = jsonDecode(
      codec.encode(VectoryDocument.sample()),
    ) as Map<String, Object?>;
    final nodes = ((json['artboards'] as List).single as Map)['nodes'] as List;
    final shape = nodes.first as Map;
    shape['rotationRadians'] = 'NaN';
    expect(() => codec.decode(jsonEncode(json)), throwsFormatException);

    shape['rotationRadians'] = 0;
    (shape['cornerRadii'] as Map)['topRight'] = -1;
    expect(() => codec.decode(jsonEncode(json)), throwsFormatException);
  });
}
