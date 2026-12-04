import '../model/vectory_document.dart';

abstract interface class DocumentCommand {
  String get label;
  bool get isNoop;

  VectoryDocument apply(VectoryDocument document);
  VectoryDocument revert(VectoryDocument document);
}

final class MoveNodeCommand implements DocumentCommand {
  const MoveNodeCommand({
    required this.nodeId,
    required this.from,
    required this.to,
  });

  final String nodeId;
  final Vec2 from;
  final Vec2 to;

  @override
  String get label => 'Mover nodo';

  @override
  bool get isNoop => from == to;

  @override
  VectoryDocument apply(VectoryDocument document) {
    return _move(document, to);
  }

  @override
  VectoryDocument revert(VectoryDocument document) {
    return _move(document, from);
  }

  VectoryDocument _move(VectoryDocument document, Vec2 position) {
    final node = document.nodeById(nodeId);
    if (node == null) {
      throw StateError('Unknown node: $nodeId');
    }
    return document.replaceNode(node.movedTo(position));
  }
}

final class ReplaceNodeCommand implements DocumentCommand {
  ReplaceNodeCommand({
    required this.before,
    required this.after,
    this.label = 'Editar nodo',
  }) {
    if (before.id != after.id) {
      throw ArgumentError('Replacement nodes must share the same id');
    }
  }

  final DocumentNode before;
  final DocumentNode after;

  @override
  final String label;

  @override
  bool get isNoop => before == after;

  @override
  VectoryDocument apply(VectoryDocument document) {
    return document.replaceNode(after);
  }

  @override
  VectoryDocument revert(VectoryDocument document) {
    return document.replaceNode(before);
  }
}

final class AddNodeCommand implements DocumentCommand {
  const AddNodeCommand({
    required this.artboardId,
    required this.node,
    required this.index,
    this.parentNodeId,
  });

  final String artboardId;
  final DocumentNode node;
  final int index;
  final String? parentNodeId;

  @override
  String get label => 'Añadir nodo';

  @override
  bool get isNoop => false;

  @override
  VectoryDocument apply(VectoryDocument document) {
    return document.insertNode(
      artboardId: artboardId,
      node: node,
      parentNodeId: parentNodeId,
      index: index,
    );
  }

  @override
  VectoryDocument revert(VectoryDocument document) {
    return document.removeNode(artboardId: artboardId, nodeId: node.id);
  }
}

final class RemoveNodeCommand implements DocumentCommand {
  const RemoveNodeCommand({
    required this.artboardId,
    required this.node,
    required this.index,
    this.parentNodeId,
  });

  final String artboardId;
  final DocumentNode node;
  final int index;
  final String? parentNodeId;

  @override
  String get label => 'Eliminar nodo';

  @override
  bool get isNoop => false;

  @override
  VectoryDocument apply(VectoryDocument document) {
    return document.removeNode(artboardId: artboardId, nodeId: node.id);
  }

  @override
  VectoryDocument revert(VectoryDocument document) {
    return document.insertNode(
      artboardId: artboardId,
      node: node,
      parentNodeId: parentNodeId,
      index: index,
    );
  }
}

/// Executes several edits as one undoable action.
final class CompositeDocumentCommand implements DocumentCommand {
  CompositeDocumentCommand({
    required this.label,
    required List<DocumentCommand> commands,
  }) : commands = List.unmodifiable(commands);

  @override
  final String label;
  final List<DocumentCommand> commands;

  @override
  bool get isNoop =>
      commands.isEmpty || commands.every((command) => command.isNoop);

  @override
  VectoryDocument apply(VectoryDocument document) {
    final next = commands.fold(
      document,
      (current, command) => command.apply(current),
    );
    return VectoryDocument(
      id: next.id,
      revision: document.revision + 1,
      artboards: next.artboards,
    );
  }

  @override
  VectoryDocument revert(VectoryDocument document) {
    final next = commands.reversed.fold(
      document,
      (current, command) => command.revert(current),
    );
    return VectoryDocument(
      id: next.id,
      revision: document.revision + 1,
      artboards: next.artboards,
    );
  }
}

/// Replaces multiple nodes while retaining one revision/history step.
final class ReplaceNodesCommand implements DocumentCommand {
  ReplaceNodesCommand({
    required this.label,
    required List<(DocumentNode, DocumentNode)> replacements,
  }) : replacements = List.unmodifiable(replacements) {
    if (this.replacements.any((pair) => pair.$1.id != pair.$2.id)) {
      throw ArgumentError('Replacement nodes must retain their ids');
    }
  }

  @override
  final String label;
  final List<(DocumentNode, DocumentNode)> replacements;

  @override
  bool get isNoop => replacements.every((pair) => pair.$1 == pair.$2);

  @override
  VectoryDocument apply(VectoryDocument document) =>
      _replace(document, after: true);

  @override
  VectoryDocument revert(VectoryDocument document) =>
      _replace(document, after: false);

  VectoryDocument _replace(VectoryDocument document, {required bool after}) {
    var next = document;
    for (final pair in replacements) {
      next = next.replaceNode(
        after ? pair.$2 : pair.$1,
        incrementRevision: false,
      );
    }
    return VectoryDocument(
      id: next.id,
      revision: document.revision + 1,
      artboards: next.artboards,
    );
  }
}

final class MoveLayerCommand implements DocumentCommand {
  const MoveLayerCommand({
    required this.artboardId,
    required this.nodeId,
    required this.fromParentNodeId,
    required this.fromIndex,
    required this.toParentNodeId,
    required this.toIndex,
  });

  final String artboardId;
  final String nodeId;
  final String? fromParentNodeId;
  final int fromIndex;
  final String? toParentNodeId;
  final int toIndex;

  @override
  String get label => 'Reordenar capa';

  @override
  bool get isNoop => fromParentNodeId == toParentNodeId && fromIndex == toIndex;

  @override
  VectoryDocument apply(VectoryDocument document) => document.moveNode(
    artboardId: artboardId,
    nodeId: nodeId,
    targetParentNodeId: toParentNodeId,
    targetIndex: toIndex,
  );

  @override
  VectoryDocument revert(VectoryDocument document) => document.moveNode(
    artboardId: artboardId,
    nodeId: nodeId,
    targetParentNodeId: fromParentNodeId,
    targetIndex: fromIndex,
  );
}

/// Groups siblings as one history action while preserving their original
/// positions and order when the action is undone.
final class GroupNodesCommand implements DocumentCommand {
  const GroupNodesCommand({
    required this.artboardId,
    required this.group,
    required this.parentNodeId,
    required this.originalIndexes,
  });

  final String artboardId;
  final GroupNode group;
  final String? parentNodeId;
  final Map<String, int> originalIndexes;

  @override
  String get label => 'Agrupar capas';

  @override
  bool get isNoop => group.children.length < 2;

  @override
  VectoryDocument apply(VectoryDocument document) {
    var next = document;
    final selectedIds = originalIndexes.keys.toSet();
    final nodes = parentNodeId == null
        ? next.activeArtboard.nodes
        : (next.nodeById(parentNodeId!) as GroupNode).children;
    final selectedNodes = nodes
        .where((node) => selectedIds.contains(node.id))
        .toList();
    for (final node in selectedNodes.reversed) {
      next = next.removeNode(artboardId: artboardId, nodeId: node.id);
    }
    final insertionIndex = originalIndexes.values.reduce(
      (a, b) => a < b ? a : b,
    );
    next = next.insertNode(
      artboardId: artboardId,
      node: group,
      parentNodeId: parentNodeId,
      index: insertionIndex,
    );
    return VectoryDocument(
      id: next.id,
      revision: document.revision + 1,
      artboards: next.artboards,
    );
  }

  @override
  VectoryDocument revert(VectoryDocument document) {
    var next = document.removeNode(artboardId: artboardId, nodeId: group.id);
    final orderedChildren = group.children.toList()
      ..sort(
        (a, b) => originalIndexes[a.id]!.compareTo(originalIndexes[b.id]!),
      );
    for (final child in orderedChildren) {
      next = next.insertNode(
        artboardId: artboardId,
        node: child,
        parentNodeId: parentNodeId,
        index: originalIndexes[child.id],
      );
    }
    return VectoryDocument(
      id: next.id,
      revision: document.revision + 1,
      artboards: next.artboards,
    );
  }
}
