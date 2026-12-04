import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/transform_handle.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  late EditorController controller;
  setUp(() => controller = EditorController()..selectNode('shape-1'));
  tearDown(() => controller.dispose());

  test(
    'flag changes target a layer without changing selection and undo exactly',
    () {
      final original = controller.document;
      expect(controller.setNodeLocked('text-1', true), isTrue);
      expect(controller.selectedNodeId, 'shape-1');
      expect(controller.document.nodeById('text-1')!.locked, isTrue);
      controller.undo();
      expect(controller.document.activeArtboard, original.activeArtboard);
      controller.redo();
      expect(controller.document.nodeById('text-1')!.locked, isTrue);
      expect(controller.setNodeVisible('text-1', false), isTrue);
      expect(controller.document.nodeById('text-1')!.visible, isFalse);
      controller.undo();
      expect(controller.document.nodeById('text-1')!.visible, isTrue);
      expect(controller.document.nodeById('text-1')!.locked, isTrue);
    },
  );

  test('noops and missing layers do not enter history', () {
    expect(controller.setNodeVisible('shape-1', true), isTrue);
    expect(controller.setNodeLocked('shape-1', false), isTrue);
    expect(controller.setNodeLocked('missing', true), isFalse);
    expect(controller.document.revision, 0);
    expect(controller.canUndo, isFalse);
  });

  test(
    'locked selection cannot be edited, transformed, deleted or reordered',
    () {
      controller.setNodeLocked('shape-1', true);
      final locked = controller.document;
      expect(controller.canEditSelectedNode, isFalse);
      expect(controller.updateSelectedPosition(x: 0), isFalse);
      expect(controller.updateSelectedSize(width: 30), isFalse);
      expect(
        controller.updateSelectedColor(const ArgbColor(0xff000000)),
        isFalse,
      );
      expect(controller.updateSelectedRotationDegrees(90), isFalse);
      expect(controller.updateSelectedCornerRadius(2), isFalse);
      expect(controller.moveLayerAbove('shape-1', 'text-1'), isFalse);
      expect(controller.moveLayerAbove('text-1', 'shape-1'), isFalse);
      controller.beginTransform(TransformHandle.rotate, const Vec2(200, 170));
      expect(controller.isDragging, isFalse);
      controller.deleteSelectedNode();
      expect(controller.document, same(locked));
      controller.setNodeLocked('shape-1', false);
      expect(controller.updateSelectedPosition(x: 0), isTrue);
    },
  );

  test(
    'hidden selection has no canvas gesture and can be restored from layers',
    () {
      controller.setNodeVisible('shape-1', false);
      expect(controller.canEditSelectedNode, isFalse);
      expect(controller.selectedNodeId, 'shape-1');
      controller.beginTransform(
        TransformHandle.bottomRight,
        const Vec2(200, 170),
      );
      expect(controller.isDragging, isFalse);
      controller.beginDrag(const Vec2(200, 180));
      expect(controller.isDragging, isFalse);
      controller.setNodeVisible('shape-1', true);
      controller.selectAt(const Vec2(200, 180));
      expect(controller.canEditSelectedNode, isTrue);
    },
  );

  test('locking and hiding a group preserve the children local states', () {
    controller.addGroup();
    final groupId = controller.selectedNodeId!;
    controller.moveLayerIntoGroup('shape-1', groupId);
    controller.setNodeLocked(groupId, true);
    controller.selectNode('shape-1');
    expect(controller.canEditSelectedNode, isFalse);
    expect(controller.moveLayerToRoot('shape-1'), isFalse);
    expect(controller.updateSelectedOpacity(.5), isFalse);
    controller.setNodeLocked(groupId, false);
    expect(controller.canEditSelectedNode, isTrue);
    controller.setNodeVisible(groupId, false);
    expect(controller.canEditSelectedNode, isFalse);
    controller.setNodeVisible(groupId, true);
    expect(controller.canEditSelectedNode, isTrue);
    expect(controller.selectedNode!.visible, isTrue);
    expect(controller.selectedNode!.locked, isFalse);
  });

  test('layer state cannot race an active transform', () {
    controller.beginTransform(
      TransformHandle.bottomRight,
      const Vec2(610, 420),
    );
    expect(controller.isDragging, isTrue);
    expect(controller.setNodeLocked('shape-1', true), isFalse);
    expect(controller.setNodeVisible('shape-1', false), isFalse);
    controller.cancelDrag();
    expect(controller.setNodeLocked('shape-1', true), isTrue);
  });

  test(
    'hidden targets and hidden group descendants are excluded from snapping',
    () {
      controller.selectNode('text-1');
      controller.updateSelectedPosition(x: 40, y: 40);
      controller.selectNode('shape-1');
      controller.updateSelectedPosition(x: 400, y: 100);
      controller.setNodeVisible('text-1', false);
      controller.beginDrag(const Vec2(401, 101));
      controller.updateDrag(const Vec2(47, 43));
      expect(controller.selectedNode!.position, const Vec2(46, 42));
      expect(controller.snapGuides, isEmpty);
      controller.cancelDrag();
      controller.addGroup();
      final groupId = controller.selectedNodeId!;
      controller.moveLayerIntoGroup('text-1', groupId);
      controller.setNodeVisible('text-1', true);
      controller.setNodeVisible(groupId, false);
      controller.beginDrag(const Vec2(401, 101));
      controller.updateDrag(const Vec2(47, 43));
      expect(controller.selectedNode!.position, const Vec2(46, 42));
      expect(controller.snapGuides, isEmpty);
    },
  );
}
