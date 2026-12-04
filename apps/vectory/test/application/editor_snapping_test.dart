import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/snapping/snap_engine.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  test('real node snaps to a neighbor, then commits one undoable move', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);

    controller.beginDrag(const Vec2(60, 60));
    controller.updateDrag(const Vec2(318, 130));

    expect(controller.selectedNodeId, 'moving');
    expect(controller.selectedNode!.position, const Vec2(310, 120));
    expect(controller.document.revision, 0);
    expect(controller.canUndo, isFalse);
    expect(
      controller.snapGuides.any((guide) => guide.axis == SnapAxis.x),
      isTrue,
    );

    controller.endDrag();
    expect(controller.document.revision, 1);
    expect(controller.snapGuides, isEmpty);
    expect(controller.selectedNode!.position, const Vec2(310, 120));

    controller.undo();
    expect(controller.selectedNode!.position, const Vec2(50, 50));
  });

  test('hysteresis releases and temporary bypass returns to raw pointer', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);

    controller.beginDrag(const Vec2(60, 60));
    controller.updateDrag(const Vec2(318, 130));
    expect(controller.selectedNode!.position.x, 310);
    controller.updateDrag(const Vec2(322, 130));
    expect(controller.selectedNode!.position.x, 310);
    controller.updateDrag(const Vec2(331, 130));
    expect(controller.selectedNode!.position.x, 320);
    controller.updateDrag(const Vec2(380, 130));
    expect(controller.selectedNode!.position.x, 370);
    expect(controller.snapGuides, isEmpty);

    controller.updateDrag(const Vec2(318, 130), bypassSnapping: true);
    expect(controller.selectedNode!.position.x, 308);
    expect(controller.snapGuides, isEmpty);
    controller.cancelDrag();
    expect(controller.selectedNode!.position, const Vec2(50, 50));
    expect(controller.document.revision, 0);
    expect(controller.snapGuides, isEmpty);
  });

  test('screen-space threshold respects viewport zoom', () {
    final controller = EditorController(initialDocument: _document());
    addTearDown(controller.dispose);

    controller.beginDrag(const Vec2(60, 60), zoom: 4);
    controller.updateDrag(const Vec2(318, 130));
    expect(controller.selectedNode!.position, const Vec2(308, 120));
    expect(controller.snapGuides, isEmpty);
  });
}

VectoryDocument _document() => VectoryDocument(
  id: 'snapping-test',
  revision: 0,
  artboards: [
    Artboard(
      id: 'artboard',
      name: 'Prueba',
      size: const Size2(500, 400),
      background: const ArgbColor(0xffffffff),
      nodes: const [
        RectangleNode(
          id: 'moving',
          name: 'Móvil',
          position: Vec2(50, 50),
          size: Size2(40, 40),
          fill: ArgbColor(0xff2988e5),
        ),
        RectangleNode(
          id: 'target',
          name: 'Referencia',
          position: Vec2(300, 200),
          size: Size2(60, 60),
          fill: ArgbColor(0xff444444),
        ),
      ],
    ),
  ],
);
