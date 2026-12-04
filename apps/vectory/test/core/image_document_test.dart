import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  final texture = ImageTexture.fromBytes(
    Uint8List.fromList([1, 2, 3, 4]),
    mimeType: 'image/png',
  );

  test('image node and fill textures survive document round trip', () {
    final source = VectoryDocument(
      id: 'images',
      revision: 2,
      artboards: [
        Artboard(
          id: 'board',
          name: 'Images',
          size: const Size2(320, 240),
          background: const ArgbColor(0xffffffff),
          nodes: [
            ImageNode(
              id: 'photo',
              name: 'Photo',
              position: const Vec2(4, 5),
              size: const Size2(120, 80),
              image: texture,
              opacity: .65,
            ),
            ShapeNode(
              id: 'shape',
              name: 'Shape',
              position: const Vec2(20, 30),
              size: const Size2(80, 60),
              kind: ShapeKind.rectangle,
              fill: const ArgbColor(0xffabcdef),
              texture: texture,
              border: NodeBorder(texture: texture),
            ),
          ],
        ),
      ],
    );

    final codec = const DocumentCodec();
    final encoded = codec.encode(source);
    final decoded = codec.decode(encoded);

    expect(decoded, source);
    expect(decoded.activeArtboard.nodeById('photo'), isA<ImageNode>());
    expect(
      decoded.activeArtboard.nodeById('photo')!.contains(const Vec2(10, 10)),
      isTrue,
    );
    expect(
      jsonDecode(encoded),
      containsPair('formatVersion', VectoryDocument.currentFormatVersion),
    );
    final json = jsonDecode(encoded) as Map<String, dynamic>;
    expect((json['resources'] as Map).length, 1);
    final shape = json['artboards'][0]['nodes'][1] as Map<String, dynamic>;
    expect(shape['textureRef'], 'image-1');
    expect(shape['borders'][0]['textureRef'], 'image-1');
    expect(
      identical(
        (decoded.activeArtboard.nodeById('photo') as ImageNode).image,
        (decoded.activeArtboard.nodeById('shape') as ShapeNode).texture,
      ),
      isTrue,
    );
  });

  test('SVG embeds image bytes for image nodes, fills, and borders', () {
    final board = Artboard(
      id: 'board',
      name: 'Images',
      size: const Size2(100, 100),
      background: const ArgbColor(0xffffffff),
      nodes: [
        ImageNode(
          id: 'photo',
          name: 'Photo',
          position: const Vec2(0, 0),
          size: const Size2(50, 50),
          image: texture,
        ),
        RectangleNode(
          id: 'fill',
          name: 'Fill',
          position: const Vec2(0, 0),
          size: const Size2(50, 50),
          fill: const ArgbColor(0xffffffff),
          texture: texture,
          border: NodeBorder(texture: texture),
        ),
      ],
    );

    final svg = const SvgDocumentEncoder().encode(board);
    final dataUri = 'data:image/png;base64,${base64Encode(texture.bytes)}';
    expect(svg.split(dataUri).length - 1, greaterThanOrEqualTo(3));
    expect(svg, contains('<pattern'));
    expect(svg, contains('<image'));
  });

  test('image resource bounds and MIME types are enforced', () {
    expect(
      () => ImageTexture.fromBytes(Uint8List(0), mimeType: 'image/png'),
      throwsArgumentError,
    );
    expect(
      () => ImageTexture.fromBytes(Uint8List(1), mimeType: 'image/gif'),
      throwsArgumentError,
    );
    expect(
      () => ImageTexture.fromBytes(
        Uint8List(ImageTexture.maximumBytes + 1),
        mimeType: 'image/png',
      ),
      throwsArgumentError,
    );
  });

  test('unknown shared resource references fail explicitly', () {
    final source = const DocumentCodec().encode(VectoryDocument.sample());
    final json = jsonDecode(source) as Map<String, dynamic>;
    final node = json['artboards'][0]['nodes'][0] as Map<String, dynamic>;
    node['textureRef'] = 'missing-image';
    expect(
      () => const DocumentCodec().decode(jsonEncode(json)),
      throwsFormatException,
    );
  });
}
