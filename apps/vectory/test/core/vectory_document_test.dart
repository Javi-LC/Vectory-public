import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  test('hit-testing prefers the topmost node', () {
    final document = VectoryDocument.sample();

    expect(document.activeArtboard.hitTest(const Vec2(300, 280))?.id, 'text-1');
    expect(
      document.activeArtboard.hitTest(const Vec2(200, 180))?.id,
      'shape-1',
    );
    expect(document.activeArtboard.hitTest(const Vec2(20, 20)), isNull);
  });

  test('replacing a node preserves order and does not mutate the source', () {
    final original = VectoryDocument.sample();
    final shape = original.nodeById('shape-1')!;

    final moved = original.replaceNode(shape.movedTo(const Vec2(10, 20)));

    expect(original.nodeById('shape-1')!.position, const Vec2(190, 170));
    expect(moved.nodeById('shape-1')!.position, const Vec2(10, 20));
    expect(moved.activeArtboard.nodes.map((node) => node.id), [
      'shape-1',
      'text-1',
    ]);
  });

  test('inserting and removing nodes preserve immutable layer order', () {
    final original = VectoryDocument.sample();
    const added = RectangleNode(
      id: 'shape-added',
      name: 'Nueva forma',
      position: Vec2(40, 50),
      size: Size2(100, 80),
      fill: ArgbColor(0xff112233),
    );

    final inserted = original.insertNode(
      artboardId: 'artboard-1',
      node: added,
      index: 1,
    );
    final removed = inserted.removeNode(
      artboardId: 'artboard-1',
      nodeId: added.id,
    );

    expect(original.nodeById(added.id), isNull);
    expect(inserted.activeArtboard.nodes.map((node) => node.id), [
      'shape-1',
      'shape-added',
      'text-1',
    ]);
    expect(removed.activeArtboard.nodes, original.activeArtboard.nodes);
    expect(inserted.revision, 1);
    expect(removed.revision, 2);
  });

  test('rejects duplicate node ids across the document', () {
    final original = VectoryDocument.sample();
    const duplicate = RectangleNode(
      id: 'text-1',
      name: 'Duplicado',
      position: Vec2(0, 0),
      size: Size2(10, 10),
      fill: ArgbColor(0xff000000),
    );

    expect(
      () => original.insertNode(artboardId: 'artboard-1', node: duplicate),
      throwsStateError,
    );
  });

  test('rejects duplicate identities hidden inside a new group', () {
    final original = VectoryDocument.sample();
    final group = GroupNode(
      id: 'group-duplicate',
      name: 'Grupo inválido',
      children: const [
        RectangleNode(
          id: 'text-1',
          name: 'Duplicado anidado',
          position: Vec2(0, 0),
          size: Size2(10, 10),
          fill: ArgbColor(0xff000000),
        ),
      ],
    );

    expect(
      () => original.insertNode(artboardId: 'artboard-1', node: group),
      throwsStateError,
    );
  });

  test('nested groups keep lookup, hit testing, and movement recursive', () {
    final document = _groupedDocument();

    expect(document.nodeById('nested-shape'), isA<RectangleNode>());
    expect(document.locateNode('nested-shape')?.parentNodeId, 'group-1');
    expect(
      document.activeArtboard.hitTest(const Vec2(25, 35))?.id,
      'nested-shape',
    );

    final group = document.nodeById('group-1')! as GroupNode;
    final moved = document.replaceNode(group.movedTo(const Vec2(100, 120)));

    expect(moved.nodeById('nested-shape')?.position, const Vec2(100, 120));
    expect(document.nodeById('nested-shape')?.position, const Vec2(20, 30));
  });

  test('moves layers between groups and rejects hierarchy cycles', () {
    final document = _groupedDocument();
    final moved = document.moveNode(
      artboardId: 'artboard',
      nodeId: 'root-shape',
      targetParentNodeId: 'group-1',
      targetIndex: 1,
    );

    expect(moved.locateNode('root-shape')?.parentNodeId, 'group-1');
    expect(
      (moved.nodeById('group-1')! as GroupNode).children.map((node) => node.id),
      ['nested-shape', 'root-shape'],
    );
    expect(
      () => moved.moveNode(
        artboardId: 'artboard',
        nodeId: 'group-1',
        targetParentNodeId: 'group-1',
        targetIndex: 0,
      ),
      throwsStateError,
    );
  });

  test('rotated leaf uses oriented hit testing and expanded group bounds', () {
    final shape = RectangleNode(
      id: 'rotated',
      name: 'Girado',
      position: const Vec2(50, 80),
      size: const Size2(100, 40),
      rotationRadians: math.pi / 2,
      fill: const ArgbColor(0xff112233),
    );
    final group = GroupNode(id: 'group', name: 'Grupo', children: [shape]);

    expect(shape.contains(const Vec2(100, 55)), isTrue);
    expect(shape.contains(const Vec2(145, 100)), isFalse);
    expect(shape.worldBounds.left, closeTo(80, .00001));
    expect(shape.worldBounds.top, closeTo(50, .00001));
    expect(group.position.x, closeTo(80, .00001));
    expect(group.position.y, closeTo(50, .00001));
    expect(group.size.width, closeTo(40, .00001));
    expect(group.size.height, closeTo(100, .00001));
  });

  test('independent radii retain equality and update only their corner', () {
    const radii = CornerRadii.all(12);
    final changed = radii.withCorner(NodeCorner.bottomRight, 30);

    expect(changed.topLeft, 12);
    expect(changed.bottomRight, 30);
    expect(changed.isUniform, isFalse);
    expect(
      changed,
      const CornerRadii(
        topLeft: 12,
        topRight: 12,
        bottomRight: 30,
        bottomLeft: 12,
      ),
    );
  });
}

VectoryDocument _groupedDocument() => VectoryDocument(
  id: 'grouped-document',
  revision: 0,
  artboards: [
    Artboard(
      id: 'artboard',
      name: 'Lienzo',
      size: const Size2(400, 300),
      background: const ArgbColor(0xffffffff),
      nodes: [
        GroupNode(
          id: 'group-1',
          name: 'Grupo',
          children: const [
            RectangleNode(
              id: 'nested-shape',
              name: 'Interior',
              position: Vec2(20, 30),
              size: Size2(80, 60),
              fill: ArgbColor(0xff112233),
            ),
          ],
        ),
        const RectangleNode(
          id: 'root-shape',
          name: 'Exterior',
          position: Vec2(180, 90),
          size: Size2(60, 60),
          fill: ArgbColor(0xff445566),
        ),
      ],
    ),
  ],
);
