import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/commands/command_history.dart';
import 'package:vectory/src/core/commands/document_command.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  test('move command is reversible and redoable', () {
    final history = CommandHistory();
    final original = VectoryDocument.sample();
    const target = Vec2(320, 240);
    const command = MoveNodeCommand(
      nodeId: 'shape-1',
      from: Vec2(190, 170),
      to: target,
    );

    final moved = history.execute(original, command);
    expect(moved.nodeById('shape-1')!.position, target);
    expect(moved.revision, 1);
    expect(history.canUndo, isTrue);

    final undone = history.undo(moved);
    expect(undone.nodeById('shape-1')!.position, const Vec2(190, 170));
    expect(undone.revision, 2);
    expect(history.canRedo, isTrue);

    final redone = history.redo(undone);
    expect(redone.nodeById('shape-1')!.position, target);
    expect(redone.revision, 3);
  });

  test('a new command clears the redo branch', () {
    final history = CommandHistory();
    final original = VectoryDocument.sample();
    const first = MoveNodeCommand(
      nodeId: 'shape-1',
      from: Vec2(190, 170),
      to: Vec2(200, 180),
    );
    const branch = MoveNodeCommand(
      nodeId: 'shape-1',
      from: Vec2(190, 170),
      to: Vec2(210, 190),
    );

    final moved = history.execute(original, first);
    final undone = history.undo(moved);
    expect(history.canRedo, isTrue);

    history.execute(undone, branch);
    expect(history.canRedo, isFalse);
  });

  test('add and remove commands restore the exact layer position', () {
    final history = CommandHistory();
    final original = VectoryDocument.sample();
    const node = TextNode(
      id: 'text-added',
      name: 'Texto añadido',
      position: Vec2(10, 20),
      size: Size2(120, 40),
      text: 'Hola',
      color: ArgbColor(0xff000000),
      fontSize: 24,
    );
    const add = AddNodeCommand(artboardId: 'artboard-1', node: node, index: 1);

    final added = history.execute(original, add);
    expect(added.activeArtboard.nodes[1], node);

    final addUndone = history.undo(added);
    expect(addUndone.nodeById(node.id), isNull);

    final addRedone = history.redo(addUndone);
    expect(addRedone.activeArtboard.nodes[1], node);

    const remove = RemoveNodeCommand(
      artboardId: 'artboard-1',
      node: node,
      index: 1,
    );
    final removed = history.execute(addRedone, remove);
    expect(removed.nodeById(node.id), isNull);

    final removeUndone = history.undo(removed);
    expect(removeUndone.activeArtboard.nodes[1], node);
  });

  test('replace command restores all edited node properties', () {
    final history = CommandHistory();
    final original = VectoryDocument.sample();
    final before = original.nodeById('shape-1')! as RectangleNode;
    final after = before.copyWith(
      position: const Vec2(12, 24),
      size: const Size2(300, 160),
      fill: const ArgbColor(0xff123456),
      cornerRadius: 8,
    );

    final edited = history.execute(
      original,
      ReplaceNodeCommand(before: before, after: after),
    );
    expect(edited.nodeById(before.id), after);

    final undone = history.undo(edited);
    expect(undone.nodeById(before.id), before);

    final redone = history.redo(undone);
    expect(redone.nodeById(before.id), after);
  });
}
