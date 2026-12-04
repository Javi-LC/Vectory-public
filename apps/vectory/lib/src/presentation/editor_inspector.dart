import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import 'editor_color_swatch.dart';
import 'editor_icons.dart';
import 'editor_color_values.dart';
import 'editor_border_picker.dart';
import 'editor_node_actions.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';
import 'editor_corner_editor.dart';
import 'editor_menu.dart';
import 'editor_movement_controls.dart';
import 'editor_mobile_move_panel.dart';
import 'editor_text_format.dart';
import 'editor_text_controls.dart';
import 'editor_tool.dart';

/// Shared inspector for the desktop panel and the compact mobile surface.
final class EditorInspectorPanel extends StatefulWidget {
  const EditorInspectorPanel({
    required this.controller,
    required this.mode,
    this.compact = false,
    this.activeCorner,
    required this.onCornerSelected,
    this.onEditEffects,
    this.onEditColor,
    this.onEditBorder,
    this.onAddBorder,
    this.onRemoveBorder,
    this.colorPickerGroup,
    super.key,
  });

  final EditorController controller;
  final EditorCanvasMode mode;
  final bool compact;
  final NodeCorner? activeCorner;
  final ValueChanged<NodeCorner?> onCornerSelected;
  final ValueChanged<Offset>? onEditEffects;
  final ValueChanged<Offset>? onEditColor;
  final void Function(int index, Offset anchor)? onEditBorder;
  final ValueChanged<Offset>? onAddBorder;
  final ValueChanged<int>? onRemoveBorder;
  final Object? colorPickerGroup;

  @override
  State<EditorInspectorPanel> createState() => _EditorInspectorPanelState();
}

final class _EditorInspectorPanelState extends State<EditorInspectorPanel> {
  bool _padMode = true;
  bool _cornersExpanded = true;
  int _mobileMode = 0;
  double _mobileSensitivity = 1;
  Offset _mobileDelta = Offset.zero;
  bool _mobileMoving = false;
  bool get _editingGesture =>
      widget.controller.isDragging && !widget.controller.isEditingAppearance;

  @override
  void didUpdateWidget(EditorInspectorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_mobileMoving &&
        (oldWidget.controller != widget.controller ||
            oldWidget.mode != widget.mode)) {
      oldWidget.controller.cancelDrag(notify: false);
      _mobileMoving = false;
      _mobileDelta = Offset.zero;
    }
  }

  @override
  void dispose() {
    if (_mobileMoving) widget.controller.cancelDrag(notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final node = widget.controller.selectedNode;
      final colors = EditorShellStyle.colorsOf(context);
      final layerState = node == null
          ? null
          : widget.controller.document.activeArtboard.layerStateOf(node.id);
      final radius = widget.compact ? BorderRadius.circular(14) : null;
      return Material(
        color: colors.inspector,
        elevation: widget.compact ? 8 : 0,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: widget.compact
                ? Border.all(color: colors.border)
                : Border(left: BorderSide(color: colors.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(node),
              Expanded(
                child: node == null
                    ? const SingleChildScrollView(
                        child: EditorEmptyState(
                          key: Key('inspector-empty'),
                          icon: EditorGlyph.layers,
                          title: 'Selecciona un objeto',
                          description:
                              'Selecciona una capa o un objeto del lienzo.',
                        ),
                      )
                    : !widget.controller.canEditSelectedNode
                    ? SingleChildScrollView(
                        child: EditorEmptyState(
                          key: const Key('inspector-layer-restricted'),
                          icon: EditorGlyph.layers,
                          title: layerState?.locked == true
                              ? 'Capa bloqueada'
                              : 'Capa oculta',
                          description: layerState?.locked == true
                              ? 'Desbloquea la capa o su grupo para editarla.'
                              : 'Muestra la capa y su grupo para editarla.',
                        ),
                      )
                    : _activePanel(node),
              ),
            ],
          ),
        ),
      );
    },
  );

  bool get _multiple => widget.controller.selectedNodeIds.length > 1;

  Widget _header(DocumentNode? node) {
    if (node == null) {
      return EditorPanelHeader(
        title: widget.mode.shortLabel,
        icon: widget.mode.icon,
      );
    }
    final colors = EditorShellStyle.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 9),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.control,
              borderRadius: BorderRadius.circular(7),
            ),
            child: SizedBox.square(
              dimension: 32,
              child: EditorIcon(
                _multiple ? EditorGlyph.layers : nodeGlyph(node),
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_multiple)
                  Text(
                    '${widget.controller.selectedNodeIds.length} objetos',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  EditorValueField(
                    key: ValueKey((
                      'inspector-name',
                      widget.controller,
                      node.id,
                    )),
                    label: 'Nombre de la capa',
                    displayLabel: '',
                    labelOnRight: true,
                    compact: true,
                    value: node.name,
                    enabled:
                        !_editingGesture &&
                        widget.controller.canEditSelectedNode,
                    onCommit: (value) =>
                        widget.controller.selectedNodeId == node.id &&
                        widget.controller.renameSelected(value),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 2),
                  child: Text(
                    _multiple ? 'Selección múltiple' : nodeTypeLabel(node),
                    style: TextStyle(fontSize: 11, color: colors.muted),
                  ),
                ),
              ],
            ),
          ),
          if (!_multiple)
            EditorNodeMenuButton(
              key: const Key('inspector-node-actions'),
              controller: widget.controller,
              nodeId: node.id,
            ),
        ],
      ),
    );
  }

  Widget _activePanel(DocumentNode node) {
    final storageKey = (widget.controller, widget.compact, widget.mode);
    final selected = _multiple
        ? widget.controller.selectedNodeIds
              .map(widget.controller.document.nodeById)
              .whereType<DocumentNode>()
              .toList()
        : const <DocumentNode>[];
    final panel = switch (widget.mode) {
      EditorCanvasMode.move => _PositionPanel(
        storageKey: storageKey,
        coordinates: _multiple
            ? [
                _pair(
                  _mixed('X', selected.map((node) => node.position.x)),
                  _mixed('Y', selected.map((node) => node.position.y)),
                ),
              ]
            : node is GroupNode
            ? [_groupMessage(node)]
            : _position(node),
        alignment: _alignment(),
        precision: _multiple || node is GroupNode ? [] : _precision(node),
      ),
      EditorCanvasMode.size => _SizePanel(
        storageKey: storageKey,
        fields: _multiple
            ? [
                _pair(
                  _mixed('W', selected.map((node) => node.size.width)),
                  _mixed('H', selected.map((node) => node.size.height)),
                ),
                _mixed(
                  'Rotación',
                  selected.map((node) => node.rotationRadians * 180 / math.pi),
                ),
              ]
            : node is GroupNode
            ? [_groupMessage(node)]
            : _size(node),
      ),
      EditorCanvasMode.style => _appearancePanel(node, storageKey),
      EditorCanvasMode.vector => _GeometryPanel(
        storageKey: storageKey,
        corners: !_multiple && node is RectangleNode
            ? EditorCornerEditor(
                controller: widget.controller,
                node: node,
                activeCorner: widget.activeCorner,
                onCornerSelected: widget.onCornerSelected,
                expanded: _cornersExpanded,
                onExpandedChanged: (value) =>
                    setState(() => _cornersExpanded = value),
              )
            : _noProperties('Esta selección no tiene geometría editable.'),
      ),
      EditorCanvasMode.text =>
        node is TextNode && !_multiple
            ? _textPanel(node, storageKey)
            : _noProperties('Selecciona un objeto de texto.'),
    };
    return KeyedSubtree(
      key: ValueKey((widget.controller, node.id, widget.mode)),
      child: panel,
    );
  }

  Widget _groupMessage(GroupNode node) => EditorEmptyState(
    key: const Key('group-inspector'),
    icon: EditorGlyph.group,
    title: '${node.children.length} elementos',
    description: 'Organiza las capas del grupo desde el panel de capas.',
  );

  Widget _noProperties(String description) => EditorEmptyState(
    icon: widget.mode.icon,
    title: widget.mode.shortLabel,
    description: description,
  );

  List<Widget> _precision(DocumentNode node) => [
    Align(
      alignment: Alignment.centerRight,
      child: EditorMoveModeToggle(
        padMode: _padMode,
        onChanged: (value) => setState(() => _padMode = value),
      ),
    ),
    _padMode
        ? EditorPrecisionPad(
            key: const Key('movement-pad'),
            controller: widget.controller,
          )
        : _arrowPad(),
    if (widget.compact)
      ExpansionTile(
        key: const PageStorageKey('precision-touch-tools'),
        dense: true,
        tilePadding: EdgeInsets.zero,
        title: const Text(
          'Reglas y controles táctiles',
          style: TextStyle(fontSize: 12),
        ),
        children: [SizedBox(height: 220, child: _mobileMovement(node))],
      ),
  ];

  Widget _appearancePanel(DocumentNode node, Object storageKey) {
    if (_multiple || node is GroupNode) {
      return _AppearancePanel(
        storageKey: storageKey,
        opacity: _noProperties(
          'Selecciona una capa para editar su apariencia.',
        ),
      );
    }
    final color = switch (node) {
      RectangleNode(:final fill) || ShapeNode(:final fill) => fill,
      TextNode(:final color) => color,
      GroupNode() || ImageNode() => null,
    };
    return _AppearancePanel(
      storageKey: storageKey,
      opacity: _opacity(
        node,
        node is ImageNode ? node.opacity : (color!.value >> 24) / 255,
      ),
      fill: color == null ? null : _fill(node, color),
      borders: color == null
          ? null
          : _InspectorGroup(
              title: 'Bordes',
              action: _borderAdd(node),
              children: _borders(node),
            ),
      effects: color == null
          ? null
          : _InspectorGroup(
              title: 'Efectos',
              action: _anchoredAction(
                icon: node.glass == null
                    ? Icons.add_rounded
                    : Icons.edit_outlined,
                label: node.glass == null ? 'Añadir cristal' : 'Editar cristal',
                onPressed: node is TextNode && node.format != null
                    ? null
                    : widget.onEditEffects,
              ),
              children: [
                if (node.glass != null)
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Cristal', style: TextStyle(fontSize: 12)),
                      ),
                      IconButton(
                        tooltip: 'Quitar cristal',
                        onPressed: _editingGesture
                            ? null
                            : () => widget.controller.updateSelectedGlass(null),
                        constraints: const BoxConstraints.tightFor(
                          width: 29,
                          height: 29,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close_rounded, size: 16),
                      ),
                    ],
                  ),
              ],
            ),
    );
  }

  Widget _textPanel(TextNode node, Object storageKey) => _TextPanel(
    storageKey: storageKey,
    typography: EditorTextControls(
      controller: widget.controller,
      node: node,
      enabled: !_editingGesture && !widget.controller.isDragging,
      sizeField: _number(
        node: node,
        key: 'inspector-font-size-field',
        label: 'Tamaño',
        value: node.fontSize,
        suffix: 'px',
        limits: (.01, 1000000),
        commit: widget.controller.updateSelectedFontSize,
      ),
    ),
    content: EditorValueField(
      key: const PageStorageKey('inspector-text-field'),
      label: 'Contenido del texto',
      value: node.text,
      multiline: true,
      enabled: !_editingGesture,
      onCommit: (value) =>
          widget.controller.selectedNodeId == node.id &&
          widget.controller.updateSelectedText(value),
    ),
    options: EditorTextFormat(
      key: ValueKey(node.id),
      controller: widget.controller,
      node: node,
      enabled: !_editingGesture,
    ),
  );

  Widget _mixed(String label, Iterable<double> values) {
    final distinct = values.map(_format).toSet();
    return EditorValueField(
      label: label,
      value: distinct.length == 1 ? distinct.first : '—',
      compact: true,
      labelOnRight: true,
      enabled: false,
      onCommit: (_) => false,
    );
  }

  Widget _pair(Widget left, Widget right) => Row(
    spacing: EditorControlStyle.smallGap,
    children: [
      Expanded(child: left),
      Expanded(child: right),
    ],
  );

  Widget _mobileMovement(DocumentNode node) => Listener(
    onPointerUp: (_) {
      if (_mobileMoving) {
        _mobileMoving = false;
        widget.controller.endDrag();
      }
    },
    onPointerCancel: (_) {
      if (_mobileMoving) {
        _mobileMoving = false;
        widget.controller.cancelDrag();
      }
    },
    child: EditorMobileMovePanel(
      x: node.position.x,
      y: node.position.y,
      mode: _mobileMode,
      sensitivity: _mobileSensitivity,
      reference: _alignmentReference,
      onPositionChanged: (x, y) =>
          widget.controller.updateSelectedPosition(x: x, y: y),
      onModeChanged: (value) => setState(() => _mobileMode = value),
      onReferenceChanged: (value) {
        if (value == 'Selección') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Selecciona varios objetos para usar esta referencia',
              ),
            ),
          );
          return;
        }
        setState(() {
          _alignmentReference = value;
        });
      },
      onSensitivityChanged: (value) =>
          setState(() => _mobileSensitivity = value),
      onMove: (dx, dy) {
        if (_mobileMode != 0 && _mobileMode != 2) {
          widget.controller.nudgeSelected(x: dx, y: dy);
          return;
        }
        if (!_mobileMoving) {
          _mobileMoving = widget.controller.beginSelectionMove();
          _mobileDelta = Offset.zero;
        }
        if (!_mobileMoving) return;
        _mobileDelta += Offset(dx, dy);
        widget.controller.updateDrag(
          Vec2(_mobileDelta.dx, _mobileDelta.dy),
          bypassSnapping: true,
        );
      },
      onAlign: (index) {
        if (index < _alignments.length) {
          _align(_alignments[index].$1);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Distribuir requiere selección múltiple'),
            ),
          );
        }
      },
    ),
  );

  List<Widget> _position(DocumentNode node) => [
    _pair(
      _number(
        node: node,
        key: 'inspector-x-field',
        label: 'X',
        value: node.position.x,
        labelOnRight: true,
        scrub: true,
        commit: (value) => widget.controller.updateSelectedPosition(x: value),
      ),
      _number(
        node: node,
        key: 'inspector-y-field',
        label: 'Y',
        value: node.position.y,
        labelOnRight: true,
        scrub: true,
        commit: (value) => widget.controller.updateSelectedPosition(y: value),
      ),
    ),
  ];

  List<Widget> _alignment() => [
    Row(
      children: [
        for (final (alignment, icon, label) in _alignments)
          Expanded(
            child: SizedBox(
              height: 30,
              child: _GridAction(
                key: Key('align-${alignment.name}'),
                icon: icon,
                label: label,
                onTap: widget.controller.canAlignSelection
                    ? () => _align(alignment)
                    : null,
              ),
            ),
          ),
        for (final (horizontal, icon, label) in [
          (true, EditorGlyph.distributeX, 'Distribuir horizontalmente'),
          (false, EditorGlyph.distributeY, 'Distribuir verticalmente'),
        ])
          Expanded(
            child: SizedBox(
              height: 30,
              child: _GridAction(
                icon: icon,
                label: label,
                onTap:
                    !_editingGesture && widget.controller.canDistributeSelection
                    ? () => widget.controller.distributeSelected(
                        horizontally: horizontal,
                      )
                    : null,
              ),
            ),
          ),
      ],
    ),
    _referenceSelector(),
  ];

  bool _align(CanvasAlignment alignment) => switch (_alignmentReference) {
    'Padre' => widget.controller.alignSelected(
      alignment,
      relativeToParent: true,
    ),
    'Selección' when _multiple => widget.controller.alignSelected(alignment),
    _ => widget.controller.alignSelectedToCanvas(alignment),
  };

  String _alignmentReference = 'Lienzo';

  Widget _referenceSelector() {
    final colors = EditorShellStyle.colorsOf(context);
    final reference = _alignmentReference == 'Selección' && !_multiple
        ? 'Lienzo'
        : _alignmentReference;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Respecto a',
            style: TextStyle(color: colors.muted, fontSize: 11),
          ),
        ),
        EditorMenuButton<String>(
          tooltip: 'Cambiar referencia de alineación',
          width: EditorMenuStyle.compactWidth,
          onSelected: (value) => setState(() {
            _alignmentReference = value;
          }),
          itemBuilder: (_) => [
            for (final label in ['Lienzo', 'Padre', 'Selección'])
              EditorMenuItem(
                value: label,
                enabled: label != 'Selección' || _multiple,
                child: Text(label),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
            child: Row(
              children: [
                Text(
                  reference,
                  style: TextStyle(color: colors.text, fontSize: 12),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: colors.muted,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _arrowPad() {
    final colors = EditorShellStyle.colorsOf(context);
    return Container(
      key: const Key('movement-arrows'),
      height: 126,
      decoration: BoxDecoration(
        color: colors.floating,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.border),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _arrowButton('↑', 0, -1, 'up'),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _arrowButton('←', -1, 0, 'left'),
                const SizedBox(width: 50),
                _arrowButton('→', 1, 0, 'right'),
              ],
            ),
            const SizedBox(height: 4),
            _arrowButton('↓', 0, 1, 'down'),
          ],
        ),
      ),
    );
  }

  Widget _arrowButton(String label, double dx, double dy, String key) {
    final colors = EditorShellStyle.colorsOf(context);
    return InkWell(
      key: Key('nudge-$key'),
      borderRadius: BorderRadius.circular(9),
      onTap: _editingGesture
          ? null
          : () {
              final step = HardwareKeyboard.instance.isShiftPressed
                  ? 10.0
                  : 1.0;
              widget.controller.nudgeSelected(x: dx * step, y: dy * step);
            },
      child: Container(
        width: 42,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.hover,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 17,
            color: colors.text.withValues(alpha: .9),
          ),
        ),
      ),
    );
  }

  List<Widget> _size(DocumentNode node) => [
    Row(
      children: [
        Expanded(
          child: _number(
            node: node,
            key: 'inspector-width-field',
            label: 'Ancho',
            displayLabel: 'W',
            labelOnRight: true,
            scrub: true,
            limits: (.01, 1000000),
            value: node.size.width,
            commit: (value) => widget.controller.updateSelectedSize(
              width: value,
              height: widget.controller.lockAspectRatio
                  ? value * node.size.height / node.size.width
                  : null,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _number(
            node: node,
            key: 'inspector-height-field',
            label: 'Alto',
            displayLabel: 'H',
            labelOnRight: true,
            scrub: true,
            limits: (.01, 1000000),
            value: node.size.height,
            commit: (value) => widget.controller.updateSelectedSize(
              height: value,
              width: widget.controller.lockAspectRatio
                  ? value * node.size.width / node.size.height
                  : null,
            ),
          ),
        ),
      ],
    ),
    Row(
      spacing: EditorControlStyle.smallGap,
      children: [
        Expanded(
          child: _number(
            node: node,
            key: 'inspector-rotation-field',
            label: 'Rotación',
            displayLabel: 'Rot.',
            labelOnRight: true,
            scrub: true,
            value: node.rotationRadians * 180 / math.pi,
            suffix: '°',
            commit: widget.controller.updateSelectedRotationDegrees,
          ),
        ),
        EditorPanelIconButton(
          key: const Key('inspector-ratio-lock'),
          icon: widget.controller.lockAspectRatio
              ? EditorGlyph.link
              : EditorGlyph.unlink,
          tooltip: widget.controller.lockAspectRatio
              ? 'Desbloquear proporción'
              : 'Bloquear proporción',
          selected: widget.controller.lockAspectRatio,
          onPressed: () => widget.controller.setLockAspectRatio(
            !widget.controller.lockAspectRatio,
          ),
        ),
      ],
    ),
  ];

  Widget _opacity(DocumentNode node, double opacity) {
    final colors = EditorShellStyle.colorsOf(context);
    return Row(
      spacing: EditorControlStyle.smallGap,
      children: [
        Text('Opacidad', style: TextStyle(color: colors.muted, fontSize: 12)),
        SizedBox(
          width: 68,
          child: _number(
            node: node,
            key: 'inspector-opacity-field',
            label: 'Opacidad',
            displayLabel: '',
            labelOnRight: true,
            value: opacity * 100,
            limits: (0, 100),
            suffix: '%',
            commit: (value) =>
                widget.controller.updateSelectedOpacity(value / 100),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 30,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                inactiveTrackColor: colors.border,
                thumbColor: colors.text,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              ),
              child: Slider(
                key: const Key('inspector-opacity-slider'),
                value: opacity,
                onChangeStart: (_) => widget.controller.beginOpacityEdit(),
                onChanged: widget.controller.previewOpacity,
                onChangeEnd: (_) => widget.controller.endOpacityEdit(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fill(DocumentNode node, ArgbColor color) => EditorValueField(
    key: const Key('inspector-color-field'),
    label: 'Color hexadecimal',
    compact: true,
    value: _formatColor(color),
    leading: Builder(
      builder: (context) => TapRegion(
        groupId: widget.colorPickerGroup,
        child: Tooltip(
          message: 'Editar relleno',
          child: InkWell(
            key: const Key('inspector-color-picker-button'),
            borderRadius: BorderRadius.circular(6),
            onTap: widget.onEditColor == null || _editingGesture
                ? null
                : () {
                    final box = context.findRenderObject();
                    if (box is RenderBox) {
                      widget.onEditColor!(box.localToGlobal(Offset.zero));
                    }
                  },
            child: EditorColorSwatch(
              color: Color(color.value),
              gradient: gradientOf(node),
              texture: textureOf(node),
              textureLayers: textureLayersOf(node),
            ),
          ),
        ),
      ),
    ),
    enabled: !_editingGesture,
    onCommit: (source) {
      if (widget.controller.selectedNodeId != node.id) return false;
      final parsed = EditorColorValues.parse(
        source,
        EditorColorFormat.hex,
        Color(color.value),
      );
      return parsed != null &&
          widget.controller.updateSelectedColor(ArgbColor(parsed.toARGB32()));
    },
  );

  Widget _anchoredAction({
    Key? key,
    required IconData icon,
    required String label,
    required ValueChanged<Offset>? onPressed,
  }) => Builder(
    builder: (context) => TapRegion(
      groupId: widget.colorPickerGroup,
      child: IconButton(
        key: key,
        tooltip: label,
        onPressed: _editingGesture || onPressed == null
            ? null
            : () {
                final box = context.findRenderObject();
                if (box is RenderBox) onPressed(box.localToGlobal(Offset.zero));
              },
        constraints: const BoxConstraints.tightFor(width: 28, height: 30),
        padding: EdgeInsets.zero,
        icon: Icon(
          icon,
          size: 16,
          color: EditorShellStyle.colorsOf(context).muted,
        ),
      ),
    ),
  );

  Widget _borderAdd(DocumentNode node) => KeyedSubtree(
    key: const Key('inspector-border-add'),
    child: _anchoredAction(
      key: bordersOf(node).isEmpty
          ? const Key('inspector-border-button')
          : null,
      icon: Icons.add_rounded,
      label: 'Añadir borde',
      onPressed: bordersOf(node).length < BorderStack.maximumBorders
          ? widget.onAddBorder
          : null,
    ),
  );

  List<Widget> _borders(DocumentNode node) {
    final colors = EditorShellStyle.colorsOf(context);
    final borders = bordersOf(node);
    return [
      for (final (index, border) in borders.indexed)
        Builder(
          builder: (context) => TapRegion(
            groupId: widget.colorPickerGroup,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.control,
                borderRadius: BorderRadius.circular(
                  EditorControlStyle.fieldRadius,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: Key(
                        index == 0
                            ? 'inspector-border-button'
                            : 'inspector-border-button-$index',
                      ),
                      borderRadius: BorderRadius.circular(
                        EditorControlStyle.fieldRadius,
                      ),
                      onTap: _editingGesture || widget.onEditBorder == null
                          ? null
                          : () {
                              final box = context.findRenderObject();
                              if (box is RenderBox) {
                                widget.onEditBorder!(
                                  index,
                                  box.localToGlobal(Offset.zero),
                                );
                              }
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          spacing: 8,
                          children: [
                            EditorColorSwatch(
                              color: Color(border.color.value),
                              gradient: border.gradient,
                              texture: border.texture,
                              textureLayers: border.textureLayers,
                            ),
                            Expanded(
                              child: Text(
                                borderStyleLabel(border.style),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key(
                      index == 0
                          ? 'inspector-border-remove'
                          : 'inspector-border-remove-$index',
                    ),
                    tooltip: 'Eliminar borde ${index + 1}',
                    onPressed: _editingGesture
                        ? null
                        : () => widget.onRemoveBorder?.call(index),
                    constraints: const BoxConstraints.tightFor(
                      width: 29,
                      height: 29,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _number({
    required DocumentNode node,
    required String key,
    required String label,
    required double value,
    required bool Function(double) commit,
    String? displayLabel,
    String? suffix,
    bool labelOnRight = false,
    bool scrub = false,
    (double, double) limits = (-1000000, 1000000),
  }) => EditorValueField(
    key: Key(key),
    label: label,
    displayLabel: displayLabel,
    labelOnRight: labelOnRight,
    compact: true,
    value: _format(value),
    suffix: suffix,
    keyboardType: _numberKeyboard,
    inputFormatters: [_numberFormatter],
    normalizeInput: (source) => _limitNumber(source, limits),
    enabled: !_editingGesture || (scrub && widget.controller.isEditingGeometry),
    onScrubStart: scrub ? widget.controller.beginGeometryEdit : null,
    onScrubUpdate: scrub
        ? (next) => commit(next.clamp(limits.$1, limits.$2))
        : null,
    onScrubEnd: scrub ? widget.controller.endGeometryEdit : null,
    onScrubCancel: scrub ? widget.controller.cancelDrag : null,
    onCommit: (source) => _commitNumber(node, source, commit),
  );

  bool _commitNumber(
    DocumentNode node,
    String source,
    bool Function(double) commit,
  ) {
    if (widget.controller.selectedNodeId != node.id) return false;
    final value = double.tryParse(source.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && commit(value);
  }
}

final _numberInput = RegExp(r'^-?[0-9]*(?:[.,][0-9]*)?$');
final _numberFormatter = TextInputFormatter.withFunction(
  (previous, next) => _numberInput.hasMatch(next.text) ? next : previous,
);

String _limitNumber(String source, (double, double) limits) {
  final value = double.tryParse(source.replaceAll(',', '.'));
  if (value == null || value.isNaN) return source;
  final bounded = value.clamp(limits.$1, limits.$2);
  return bounded == value
      ? source
      : bounded.toString().replaceFirst(RegExp(r'\.0$'), '');
}

const _numberKeyboard = TextInputType.numberWithOptions(
  signed: true,
  decimal: true,
);

const _alignments = [
  (CanvasAlignment.left, EditorGlyph.alignLeft, 'Alinear a la izquierda'),
  (
    CanvasAlignment.centerX,
    EditorGlyph.alignCenterX,
    'Centrar horizontalmente',
  ),
  (CanvasAlignment.right, EditorGlyph.alignRight, 'Alinear a la derecha'),
  (CanvasAlignment.top, EditorGlyph.alignTop, 'Alinear arriba'),
  (CanvasAlignment.centerY, EditorGlyph.alignCenterY, 'Centrar verticalmente'),
  (CanvasAlignment.bottom, EditorGlyph.alignBottom, 'Alinear abajo'),
];

final class _PositionPanel extends StatelessWidget {
  const _PositionPanel({
    required this.storageKey,
    required this.coordinates,
    required this.alignment,
    required this.precision,
  });

  final Object storageKey;
  final List<Widget> coordinates, alignment, precision;

  @override
  Widget build(BuildContext context) => _InspectorPage(
    storageKey: storageKey,
    children: [
      const EditorSectionTitle('Posición'),
      ...coordinates,
      _InspectorGroup(title: 'Alineación y distribución', children: alignment),
      if (precision.isNotEmpty)
        _InspectorGroup(title: 'Movimiento de precisión', children: precision),
    ],
  );
}

final class _SizePanel extends StatelessWidget {
  const _SizePanel({required this.storageKey, required this.fields});

  final Object storageKey;
  final List<Widget> fields;

  @override
  Widget build(BuildContext context) => _InspectorPage(
    storageKey: storageKey,
    children: [const EditorSectionTitle('Tamaño y rotación'), ...fields],
  );
}

final class _AppearancePanel extends StatelessWidget {
  const _AppearancePanel({
    required this.storageKey,
    required this.opacity,
    this.fill,
    this.borders,
    this.effects,
  });

  final Object storageKey;
  final Widget opacity;
  final Widget? fill, borders, effects;

  @override
  Widget build(BuildContext context) => _InspectorPage(
    storageKey: storageKey,
    children: [
      const EditorSectionTitle('Apariencia'),
      opacity,
      if (fill case final value?)
        _InspectorGroup(title: 'Relleno', children: [value]),
      ?borders,
      ?effects,
    ],
  );
}

final class _GeometryPanel extends StatelessWidget {
  const _GeometryPanel({required this.storageKey, required this.corners});

  final Object storageKey;
  final Widget corners;

  @override
  Widget build(BuildContext context) => _InspectorPage(
    storageKey: storageKey,
    children: [const EditorSectionTitle('Geometría'), corners],
  );
}

final class _TextPanel extends StatelessWidget {
  const _TextPanel({
    required this.storageKey,
    required this.typography,
    required this.content,
    required this.options,
  });

  final Object storageKey;
  final Widget typography, content, options;

  @override
  Widget build(BuildContext context) => _InspectorPage(
    storageKey: storageKey,
    children: [const EditorSectionTitle('Texto'), typography, content, options],
  );
}

final class _InspectorPage extends StatelessWidget {
  const _InspectorPage({required this.storageKey, required this.children});

  final Object storageKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: PageStorageKey(storageKey),
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    child: Column(
      key: const Key('node-inspector'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EditorControlStyle.smallGap,
      children: children,
    ),
  );
}

final class _InspectorGroup extends StatelessWidget {
  const _InspectorGroup({
    required this.title,
    required this.children,
    this.action,
  });

  final String title;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: EditorShellStyle.colorsOf(context).border),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EditorControlStyle.smallGap,
      children: [
        EditorSectionTitle(title, trailing: action),
        ...children,
      ],
    ),
  );
}

final class _GridAction extends StatelessWidget {
  const _GridAction({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final EditorGlyph icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: EditorIcon(
            icon,
            size: 20,
            color: onTap == null
                ? EditorShellStyle.colorsOf(context).muted
                      .withValues(alpha: .35)
                : null,
          ),
        ),
      ),
    ),
  );
}

String _format(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

String _formatColor(ArgbColor color) {
  final hex = color.value.toRadixString(16).padLeft(8, '0').toUpperCase();
  return hex.startsWith('FF') ? '#${hex.substring(2)}' : '#$hex';
}
