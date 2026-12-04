import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/snapping/snap_engine.dart';
import 'package:vectory/src/application/transform_handle.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  test(
    'canvas resize follows the ratio lock while default remains unlocked',
    () {
      final controller = EditorController(initialDocument: _document());
      addTearDown(controller.dispose);
      controller.selectNode('moving');
      expect(controller.lockAspectRatio, isFalse);

      controller.setLockAspectRatio(true);
      controller.beginTransform(TransformHandle.right, const Vec2(150, 90));
      controller.updateTransform(const Vec2(170, 90), bypassSnapping: true);
      final preview = controller.selectedNode!;
      expect(preview.size.width, 120);
      expect(preview.size.height, 96);
      expect(preview.center.y, 90);
      controller.cancelDrag();
    },
  );

  test('edge resize previews, snaps and commits once with undo', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);
    controller.selectNode('moving');

    controller.beginTransform(TransformHandle.right, const Vec2(150, 90));
    controller.updateTransform(const Vec2(169, 90));
    final preview = controller.selectedNode! as RectangleNode;
    expect(preview.position, const Vec2(50, 50));
    expect(preview.size.width, 120);
    expect(controller.document.revision, 0);
    expect(controller.canUndo, isFalse);
    expect(controller.snapGuides, isNotEmpty);

    controller.endTransform();
    expect(controller.document.revision, 1);
    expect(controller.snapGuides, isEmpty);
    controller.undo();
    expect(controller.selectedNode!.size.width, 100);
    controller.redo();
    expect(controller.selectedNode!.size.width, 120);
  });

  test('rotation snaps to 45 degrees and survives round-trip', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);
    controller.selectNode('moving');

    controller.beginTransform(TransformHandle.rotate, const Vec2(100, 22));
    controller.updateTransform(const Vec2(160, 30));
    expect(
      controller.selectedNode!.rotationRadians,
      closeTo(math.pi / 4, .0001),
    );
    expect(controller.snapGuides.single.kind, SnapGuideKind.rotation);
    controller.endTransform();

    final restored = const DocumentCodec().decode(controller.encodeDocument());
    expect(
      restored.nodeById('moving')!.rotationRadians,
      closeTo(math.pi / 4, .0001),
    );
    controller.undo();
    expect(controller.selectedNode!.rotationRadians, 0);
  });

  test('one corner radius matches another without changing other corners', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);
    controller.selectNode('moving');

    controller.beginTransform(
      TransformHandle.radiusTopLeft,
      const Vec2(60, 60),
    );
    controller.updateTransform(const Vec2(72, 72));
    final preview = controller.selectedNode! as RectangleNode;
    expect(preview.cornerRadii.topLeft, 20);
    expect(preview.cornerRadii.topRight, 20);
    expect(preview.cornerRadii.bottomRight, 8);
    expect(controller.snapGuides.single.kind, SnapGuideKind.radius);
    controller.endTransform();
    controller.undo();
    expect((controller.selectedNode! as RectangleNode).cornerRadii.topLeft, 8);
  });

  test('rotated side resize preserves the opposite edge and can cancel', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);
    controller.selectNode('moving');
    expect(controller.updateSelectedRotationDegrees(45), isTrue);
    final before = controller.selectedNode!;
    final fixedBefore = before.localToWorld(const Vec2(-50, 0));
    final delta = rotateOffset(const Vec2(30, 0), before.rotationRadians);

    controller.beginTransform(TransformHandle.right, before.center);
    controller.updateTransform(before.center + delta, bypassSnapping: true);
    final preview = controller.selectedNode!;
    final fixedAfter = preview.localToWorld(Vec2(-preview.size.width / 2, 0));
    expect(preview.size.width, closeTo(130, .00001));
    expect(preview.size.height, 80);
    expect(fixedAfter.x, closeTo(fixedBefore.x, .00001));
    expect(fixedAfter.y, closeTo(fixedBefore.y, .00001));
    controller.cancelDrag();
    expect(controller.selectedNode!.size.width, 100);
    expect(controller.document.revision, 1);
  });
}

VectoryDocument _document() => VectoryDocument(
  id: 'transform-test',
  revision: 0,
  artboards: [
    Artboard(
      id: 'artboard',
      name: 'Test',
      size: const Size2(500, 400),
      background: const ArgbColor(0xffffffff),
      nodes: const [
        RectangleNode(
          id: 'moving',
          name: 'Moving',
          position: Vec2(50, 50),
          size: Size2(100, 80),
          fill: ArgbColor(0xff2988e5),
          cornerRadii: CornerRadii(
            topLeft: 8,
            topRight: 20,
            bottomRight: 8,
            bottomLeft: 8,
          ),
        ),
        RectangleNode(
          id: 'target',
          name: 'Target',
          position: Vec2(270, 150),
          size: Size2(120, 80),
          fill: ArgbColor(0xff444444),
          cornerRadii: CornerRadii.all(14),
        ),
      ],
    ),
  ],
);
