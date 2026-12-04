import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/glass_material.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  const codec = DocumentCodec();
  final sample = VectoryDocument.sample();

  for (var version = 1; version <= 7; version++) {
    test(
      'v$version without glass loads and upgrades without inventing glass',
      () {
        final source = _legacyJson(version);
        final restored = codec.decode(jsonEncode(source));
        expect(restored, sample);
        expect(
          restored.activeArtboard.nodes.every((node) => node.glass == null),
          isTrue,
        );
        final upgraded = jsonDecode(codec.encode(restored)) as Map;
        expect(upgraded['formatVersion'], VectoryDocument.currentFormatVersion);
        expect(codec.decode(jsonEncode(upgraded)), sample);
        expect(codec.encode(restored), isNot(contains('"glass"')));
      },
    );

    test('v$version rejects glass instead of silently dropping it', () {
      final source = _legacyJson(version);
      _nodes(source).first['glass'] = _glassJson();
      expect(() => codec.decode(jsonEncode(source)), throwsFormatException);
    });
  }

  test(
    'v8 round-trip retains all leaf types, nested glass and source styles',
    () {
      final gradient = FillGradient(
        kind: GradientKind.angular,
        stops: const [
          GradientStop(0, ArgbColor(0xff123456)),
          GradientStop(1, ArgbColor(0xffabcdef)),
        ],
      );
      final nodes = <DocumentNode>[
        sample.nodeById('shape-1')!,
        sample.nodeById('text-1')!,
        const ShapeNode(
          id: 'star',
          name: 'Star',
          position: Vec2(10, 20),
          size: Size2(80, 80),
          kind: ShapeKind.star,
          fill: ArgbColor(0xff123456),
        ),
      ];
      final original = _document([
        GroupNode(
          id: 'group',
          name: 'Glass leaves',
          children: [
            for (final node in nodes)
              withGlass(
                withBorders(withGradient(node, gradient), [NodeBorder()]),
                GlassMaterial(
                  blur: 32,
                  refraction: 24,
                  thickness: 40,
                  reflection: 1,
                  tint: const ArgbColor(0x80445566),
                ),
              ),
          ],
        ),
      ]);
      final encoded = codec.encode(original);
      final restored = codec.decode(encoded);
      expect(
        jsonDecode(encoded)['formatVersion'],
        VectoryDocument.currentFormatVersion,
      );
      expect(restored, original);
      expect(restored.hashCode, original.hashCode);
      expect(codec.encode(restored), encoded);
      expect(restored.locateNode('star')!.parentNodeId, 'group');
    },
  );

  test('v8 rejects glass on groups at every depth', () {
    final nested = GroupNode(id: 'inner', name: 'Inner', children: []);
    final source = jsonDecode(
      codec.encode(
        _document([
          GroupNode(id: 'outer', name: 'Outer', children: [nested]),
        ]),
      ),
    ) as Map<String, dynamic>;
    final outer = _nodes(source).single;
    final inner = (outer['children'] as List).single as Map;
    inner['glass'] = _glassJson();
    expect(() => codec.decode(jsonEncode(source)), throwsFormatException);
    inner.remove('glass');
    outer['glass'] = _glassJson();
    expect(() => codec.decode(jsonEncode(source)), throwsFormatException);
  });

  for (final invalid in <Object?>[
    false,
    [],
    {},
    {..._glassJson()}..remove('blur'),
    {..._glassJson(), 'blur': -1},
    {..._glassJson(), 'blur': 32.01},
    {..._glassJson(), 'blur': 'NaN'},
    {..._glassJson(), 'refraction': -.01},
    {..._glassJson(), 'refraction': 24.01},
    {..._glassJson(), 'refraction': true},
    {..._glassJson(), 'thickness': 3.99},
    {..._glassJson(), 'thickness': 40.01},
    {..._glassJson(), 'reflection': -.01},
    {..._glassJson(), 'reflection': 1.01},
    {..._glassJson(), 'tint': -1},
    {..._glassJson(), 'tint': 0x100000000},
    {..._glassJson(), 'tint': 1.5},
  ].indexed) {
    test('v8 rejects invalid glass payload ${invalid.$1}', () {
      final source = _legacyJson(8);
      _nodes(source).first['glass'] = invalid.$2;
      expect(() => codec.decode(jsonEncode(source)), throwsFormatException);
    });
  }

  test('an explicit null glass is equivalent to an absent material', () {
    final source = _legacyJson(8);
    _nodes(source).first['glass'] = null;
    expect(codec.decode(jsonEncode(source)), sample);
  });
}

Map<String, dynamic> _glassJson() => {
  'blur': 12,
  'refraction': 10,
  'thickness': 24,
  'reflection': .65,
  'tint': 0x18ffffff,
};

Map<String, dynamic> _legacyJson(int version) {
  final source = jsonDecode(
    const DocumentCodec().encode(VectoryDocument.sample()),
  ) as Map<String, dynamic>;
  source['formatVersion'] = version;
  for (final node in _nodes(source)) {
    if (version < 3) {
      node.remove('visible');
      node.remove('locked');
    }
    if (version == 1) {
      node.remove('rotationRadians');
      final radii = node.remove('cornerRadii') as Map?;
      if (radii != null) node['cornerRadius'] = radii['topLeft'];
    }
    if (version < 5) node.remove('gradient');
    if (version < 7) node.remove('borders');
  }
  return source;
}

List<Map<String, dynamic>> _nodes(Map<String, dynamic> source) =>
    (((source['artboards'] as List).single as Map)['nodes'] as List)
        .cast<Map<String, dynamic>>();

VectoryDocument _document(List<DocumentNode> nodes) => VectoryDocument(
  id: 'glass-document',
  revision: 3,
  artboards: [
    Artboard(
      id: 'artboard',
      name: 'Artboard',
      size: const Size2(600, 400),
      background: const ArgbColor(0xffeeeeee),
      nodes: nodes,
    ),
  ],
);
