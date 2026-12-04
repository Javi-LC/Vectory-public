import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';

void main() {
  FillGradient gradient(GradientKind kind) => FillGradient(
    kind: kind,
    angle: .75,
    center: const Vec2(.3, .6),
    radius: .8,
    stops: const [
      GradientStop(0, ArgbColor(0xffff0000)),
      GradientStop(.4, ArgbColor(0x8000ff00)),
      GradientStop(1, ArgbColor(0xff0000ff)),
    ],
  );
  for (final kind in GradientKind.values) {
    for (final id in ['shape-1', 'text-1']) {
      test('$kind on $id persists, cancels and commits one undo step', () {
        final controller = EditorController()..selectNode(id);
        addTearDown(controller.dispose);
        final original = controller.document;
        controller.beginColorEdit();
        controller.previewGradient(gradient(kind));
        expect(controller.document.revision, original.revision);
        expect(controller.canUndo, isFalse);
        controller.cancelDrag();
        expect(controller.document, same(original));
        controller.beginColorEdit();
        controller.previewGradient(gradient(kind));
        controller.previewGradient(gradient(kind).copyWith(angle: 1.5));
        controller.endColorEdit();
        final after = controller.document;
        expect(after.revision, original.revision + 1);
        expect(
          const DocumentCodec().decode(controller.encodeDocument()),
          after,
        );
        controller.undo();
        expect(controller.selectedNode, original.nodeById(id));
        controller.redo();
        expect(controller.selectedNode, after.nodeById(id));
        controller.updateSelectedOpacity(.25);
        expect(
          gradientOf(controller.selectedNode!),
          gradientOf(after.nodeById(id)!),
        );
        controller.beginColorEdit();
        controller.previewColor(const ArgbColor(0xff123456));
        controller.endColorEdit();
        expect(gradientOf(controller.selectedNode!), isNull);
        controller.undo();
        expect(gradientOf(controller.selectedNode!), isNotNull);
      });
    }
  }
  test('shape geometry and layer commands retain immutable stops', () {
    final stops = [
      const GradientStop(0, ArgbColor(0xffff0000)),
      const GradientStop(1, ArgbColor(0xff0000ff)),
    ];
    final fill = FillGradient(kind: GradientKind.linear, stops: stops);
    stops.clear();
    expect(fill.stops.length, 2);
    final node = ShapeNode(
      id: 'star',
      name: 'Star',
      position: const Vec2(0, 0),
      size: const Size2(80, 50),
      kind: ShapeKind.star,
      fill: const ArgbColor(0xffffffff),
      gradient: fill,
    );
    expect(
      gradientOf(node.movedTo(const Vec2(12, 24)).withLayerState(locked: true)),
      fill,
    );
  });
  test('legacy v4 loads and malformed gradients fail explicitly', () {
    final codec = const DocumentCodec();
    final json = jsonDecode(
      codec.encode(VectoryDocument.sample()),
    ) as Map<String, dynamic>;
    json['formatVersion'] = 4;
    expect(codec.decode(jsonEncode(json)), VectoryDocument.sample());
    json['formatVersion'] = 5;
    final node = json['artboards'][0]['nodes'][0] as Map<String, dynamic>;
    for (final stops in [
      [],
      [
        {'position': 1, 'color': 0xffffffff},
        {'position': 0, 'color': 0xff000000},
      ],
      [
        {'position': -1, 'color': 0xffffffff},
        {'position': 1, 'color': 0xff000000},
      ],
    ]) {
      node['gradient'] = {
        'kind': 'linear',
        'angle': 0,
        'center': {'x': .5, 'y': .5},
        'radius': .5,
        'stops': stops,
      };
      expect(() => codec.decode(jsonEncode(json)), throwsFormatException);
    }
  });
  test(
    'SVG uses native gradients with alpha; angular fails without flattening',
    () {
      for (final kind in GradientKind.values) {
        final document = VectoryDocument.sample();
        final node = withGradient(
          document.nodeById('shape-1')!,
          gradient(kind),
        );
        final artboard = document.activeArtboard.replaceNode(node);
        if (kind == GradientKind.angular) {
          expect(
            () => const SvgDocumentEncoder().encode(artboard),
            throwsFormatException,
          );
        } else {
          final svg = const SvgDocumentEncoder().encode(artboard);
          expect(
            svg,
            contains(
              kind == GradientKind.linear
                  ? '<linearGradient'
                  : '<radialGradient',
            ),
          );
          expect(svg, contains('stop-color="#00FF00" stop-opacity="0.502"'));
          expect(svg, contains('fill="url(#vectory-gradient-shape-1)"'));
        }
      }
    },
  );
}
