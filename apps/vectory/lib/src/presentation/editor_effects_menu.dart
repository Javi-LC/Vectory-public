import 'package:flutter/material.dart';

import '../application/editor_controller.dart';
import '../core/model/glass_material.dart';
import '../core/model/vectory_document.dart';
import 'editor_glass_picker.dart';
import 'editor_menu.dart';

/// Opens the effect editor supported by Vectory's document model.
Future<void> showInspectorEffects({
  required BuildContext context,
  required EditorController controller,
  required Offset anchor,
}) async {
  final node = controller.selectedNode;
  if (node == null ||
      node is GroupNode ||
      controller.isDragging ||
      !controller.canEditSelectedNode ||
      !controller.beginGlassEdit()) {
    return;
  }

  var completed = false;
  final navigator = Navigator.of(context);
  const panelHeight = 500.0;
  final material = node.glass ?? GlassMaterial.regular;
  if (node.glass == null) controller.previewGlass(material);
  try {
    await showEditorMenu<void>(
      context: context,
      anchor: anchor,
      width: 320,
      items: [
        PopupMenuItem<void>(
          enabled: false,
          padding: EdgeInsets.zero,
          height: panelHeight,
          child: SizedBox(
            height: panelHeight,
            child: EditorGlassPicker(
              initialMaterial: material,
              onChanged: controller.previewGlass,
              onClose: () {
                controller.endGlassEdit();
                completed = true;
                navigator.pop();
              },
              onCancel: () {
                controller.cancelDrag();
                completed = true;
                navigator.pop();
              },
            ),
          ),
        ),
      ],
    );
  } finally {
    if (!completed && controller.isEditingGlass) {
      controller.cancelDrag();
    }
  }
}
