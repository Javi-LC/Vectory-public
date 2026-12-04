import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/editor_workspace.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  test('tabs keep separate documents, selections and reversible histories', () {
    final initial = EditorController()..selectNode('shape-1');
    final workspace = EditorWorkspace(initial, ownsInitial: true);
    addTearDown(workspace.dispose);
    initial.nudgeSelected(x: 12, y: 0);
    final edited = initial.document;
    final second = workspace.createDocument(name: 'Segundo');
    second.addShape(ShapeKind.ellipse);
    expect(second.document.activeArtboard.nodes.single, isA<ShapeNode>());
    workspace.activate(initial);
    expect(initial.document, same(edited));
    expect(initial.selectedNodeId, 'shape-1');
    initial.undo();
    expect(initial.selectedNode!.position, const Vec2(190, 170));
    expect(second.document.activeArtboard.nodes, hasLength(1));
    workspace.activate(second);
    second.undo();
    expect(second.document.activeArtboard.nodes, isEmpty);
    expect(initial.document.activeArtboard.nodes, hasLength(2));
  });

  test('closing all tabs keeps unsaved projects available from Home', () {
    final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
    addTearDown(workspace.dispose);
    final initial = workspace.active!;
    final other = workspace.createDocument();
    other.addText();
    final document = other.document;
    workspace.closeTab(initial);
    workspace.closeTab(other);
    expect(workspace.isHome, isTrue);
    expect(workspace.documents, hasLength(2));
    workspace.activate(other);
    expect(other.document, same(document));
    expect(other.hasUnsavedChanges, isTrue);
    expect(other.canUndo, isTrue);
  });

  test('duplicate has new document identity and does not share history', () {
    final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
    addTearDown(workspace.dispose);
    final source = workspace.active!;
    final copy = workspace.duplicate(source);
    expect(copy.document.id, isNot(source.document.id));
    copy.selectNode('shape-1');
    copy.nudgeSelected(x: 50, y: 20);
    expect(source.document.nodeById('shape-1')!.position, const Vec2(190, 170));
    expect(source.canUndo, isFalse);
    expect(copy.canUndo, isTrue);
  });

  test('pad and opacity preview each commit one command and cancel safely', () {
    final controller = EditorController()..selectNode('shape-1');
    addTearDown(controller.dispose);
    final initial = controller.selectedNode;
    expect(controller.beginSelectionMove(), isTrue);
    for (var i = 0; i < 12; i++) {
      controller.updateDrag(Vec2(i.toDouble(), 5), bypassSnapping: true);
    }
    expect(controller.document.revision, 0);
    controller.endDrag();
    expect(controller.document.revision, 1);
    controller.undo();
    expect(controller.selectedNode, initial);
    final revision = controller.document.revision;
    controller.beginOpacityEdit();
    controller.previewOpacity(.7);
    controller.previewOpacity(.4);
    expect(controller.document.revision, revision);
    controller.endOpacityEdit();
    expect(controller.document.revision, revision + 1);
    controller.undo();
    expect(controller.selectedNode, initial);
    controller.beginOpacityEdit();
    controller.previewOpacity(.2);
    controller.cancelDrag();
    expect(controller.selectedNode, initial);
    expect(controller.isDragging, isFalse);
  });
}
