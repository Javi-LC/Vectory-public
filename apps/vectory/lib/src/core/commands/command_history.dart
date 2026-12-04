import '../model/vectory_document.dart';
import 'document_command.dart';

final class CommandHistory {
  final List<DocumentCommand> _undoStack = [];
  final List<DocumentCommand> _redoStack = [];

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  int get undoDepth => _undoStack.length;
  int get redoDepth => _redoStack.length;

  VectoryDocument execute(VectoryDocument document, DocumentCommand command) {
    if (command.isNoop) {
      return document;
    }
    final next = command.apply(document);
    _undoStack.add(command);
    _redoStack.clear();
    return next;
  }

  VectoryDocument undo(VectoryDocument document) {
    if (!canUndo) {
      return document;
    }
    final command = _undoStack.removeLast();
    final next = command.revert(document);
    _redoStack.add(command);
    return next;
  }

  VectoryDocument redo(VectoryDocument document) {
    if (!canRedo) {
      return document;
    }
    final command = _redoStack.removeLast();
    final next = command.apply(document);
    _undoStack.add(command);
    return next;
  }

  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }
}
