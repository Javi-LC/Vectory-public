import 'package:flutter/material.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import 'editor_icons.dart';
import 'editor_menu.dart';

enum _NodeAction { visibility, lock, extract, delete }

List<EditorMenuItem<_NodeAction>> _items(
  EditorController controller,
  String nodeId,
) {
  final node = controller.document.nodeById(nodeId);
  final nested = controller.document.locateNode(nodeId)?.parentNodeId != null;
  final locked =
      controller.document.activeArtboard.layerStateOf(nodeId)?.locked != false;
  return [
    if (node != null) ...[
      EditorContextMenuItem(
        key: const Key('toggle-node-visibility'),
        value: _NodeAction.visibility,
        enabled: !controller.isDragging,
        icon: node.visible ? 'lucide-eye-off' : 'lucide-eye',
        label: node.visible ? 'Ocultar capa' : 'Mostrar capa',
      ),
      EditorContextMenuItem(
        key: const Key('toggle-node-lock'),
        value: _NodeAction.lock,
        enabled: !controller.isDragging,
        icon: node.locked ? 'lucide-lock-open' : 'lucide-lock',
        label: node.locked ? 'Desbloquear capa' : 'Bloquear capa',
      ),
    ],
    if (nested)
      EditorContextMenuItem(
        value: _NodeAction.extract,
        enabled: !controller.isDragging && !locked,
        icon: 'folder-up',
        label: 'Sacar del grupo',
      ),
    if (node != null) const EditorContextMenuDivider<_NodeAction>(),
    EditorContextMenuItem(
      key: const Key('delete-node-button'),
      value: _NodeAction.delete,
      enabled: node != null && !controller.isDragging && !locked,
      icon: 'lucide-trash',
      label: node is GroupNode ? 'Eliminar grupo' : 'Eliminar capa',
      destructive: true,
    ),
  ];
}

void _apply(EditorController controller, String nodeId, _NodeAction action) {
  if (controller.isDragging || controller.document.nodeById(nodeId) == null) {
    return;
  }
  controller.selectNode(nodeId);
  switch (action) {
    case _NodeAction.visibility:
      final node = controller.document.nodeById(nodeId)!;
      controller.setNodeVisible(nodeId, !node.visible);
    case _NodeAction.lock:
      final node = controller.document.nodeById(nodeId)!;
      controller.setNodeLocked(nodeId, !node.locked);
    case _NodeAction.extract:
      controller.moveLayerToRoot(nodeId);
    case _NodeAction.delete:
      controller.deleteSelectedNode();
  }
}

Future<void> showEditorNodeActions({
  required BuildContext context,
  required EditorController controller,
  required String nodeId,
  required Offset anchor,
}) async {
  if (controller.isDragging || controller.document.nodeById(nodeId) == null) {
    return;
  }
  controller.selectNode(nodeId);
  final action = await showEditorContextMenu<_NodeAction>(
    context: context,
    anchor: anchor,
    items: _items(controller, nodeId),
  );
  if (context.mounted && action != null) _apply(controller, nodeId, action);
}

final class EditorNodeMenuButton extends StatelessWidget {
  const EditorNodeMenuButton({
    required this.controller,
    required this.nodeId,
    super.key,
  });

  final EditorController controller;
  final String nodeId;

  @override
  Widget build(BuildContext context) => EditorMenuButton<_NodeAction>(
    tooltip: 'Acciones de la capa',
    width: 224,
    itemBuilder: (context) => _items(controller, nodeId),
    onSelected: (action) => _apply(controller, nodeId, action),
    child: const SizedBox(
      width: 36,
      height: 40,
      child: Center(child: EditorIcon(EditorGlyph.more, size: 18)),
    ),
  );
}
