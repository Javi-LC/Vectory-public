import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import 'editor_icons.dart';
import 'editor_menu.dart';
import 'editor_node_actions.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

enum _CreateLayer { rectangle, text, group, image }

enum _LayerTreeAction { expand, collapse }

final class EditorSidebar extends StatefulWidget {
  const EditorSidebar({
    required this.controller,
    this.onImportImage,
    this.showCreationActions = true,
    super.key,
  });

  final EditorController controller;
  final VoidCallback? onImportImage;
  final bool showCreationActions;

  @override
  State<EditorSidebar> createState() => _EditorSidebarState();
}

final class _EditorSidebarState extends State<EditorSidebar> {
  final Set<String> _expandedGroups = {};
  final Set<String> _knownGroups = {};
  String? _treeDocumentId;
  String? _draggedNodeId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final colors = EditorShellStyle.colorsOf(context);
        final nodes = controller.document.activeArtboard.nodes;
        if (_treeDocumentId != controller.document.id) {
          _expandedGroups.clear();
          _knownGroups.clear();
          _treeDocumentId = controller.document.id;
        }
        final groups = _groupIds(nodes).toSet();
        _expandedGroups.addAll(groups.difference(_knownGroups));
        _expandedGroups.retainAll(groups);
        _knownGroups
          ..clear()
          ..addAll(groups);
        final rows = _visibleRows(nodes, expandedGroups: _expandedGroups);
        final canExtract =
            controller.document
                .locateNode(_draggedNodeId ?? '')
                ?.parentNodeId !=
            null;
        return Material(
          color: colors.panel,
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EditorPanelHeader(
                  title: 'Capas',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.canGroupSelection)
                        IconButton(
                          key: const Key('group-selected-layers-button'),
                          tooltip: 'Agrupar capas seleccionadas',
                          onPressed: controller.groupSelection,
                          icon: const EditorIcon(EditorGlyph.group, size: 18),
                        ),
                      EditorMenuButton<_LayerTreeAction>(
                        key: const Key('layer-tree-options'),
                        tooltip: 'Opciones de capas',
                        width: 224,
                        itemBuilder: (_) => const [
                          EditorMenuItem(
                            value: _LayerTreeAction.expand,
                            child: Text('Expandir todos los grupos'),
                          ),
                          EditorMenuItem(
                            value: _LayerTreeAction.collapse,
                            child: Text('Contraer todos los grupos'),
                          ),
                        ],
                        onSelected: (action) => setState(() {
                          _expandedGroups.clear();
                          if (action == _LayerTreeAction.expand) {
                            _expandedGroups.addAll(_groupIds(nodes));
                          }
                        }),
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: Icon(
                            Icons.format_list_bulleted_rounded,
                            size: 18,
                            color: colors.muted,
                          ),
                        ),
                      ),
                      if (widget.showCreationActions) ...[
                        EditorMenuButton<_CreateLayer>(
                          key: const Key('add-layer-button'),
                          tooltip: 'Crear capa',
                          width: 220,
                          onSelected: (action) => switch (action) {
                            _CreateLayer.rectangle => controller.addRectangle(),
                            _CreateLayer.text => controller.addText(),
                            _CreateLayer.group => controller.addGroup(),
                            _CreateLayer.image => widget.onImportImage?.call(),
                          },
                          itemBuilder: (context) => [
                            _createItem(
                              _CreateLayer.rectangle,
                              EditorGlyph.rectangle,
                              'Rectángulo',
                              'add-rectangle-button',
                            ),
                            _createItem(
                              _CreateLayer.text,
                              EditorGlyph.text,
                              'Texto',
                              'add-text-button',
                            ),
                            _createItem(
                              _CreateLayer.group,
                              EditorGlyph.group,
                              'Grupo',
                              'add-group-button',
                            ),
                            if (widget.onImportImage != null)
                              _createItem(
                                _CreateLayer.image,
                                EditorGlyph.image,
                                'Imagen',
                                'add-image-menu-item',
                              ),
                          ],
                          child: const SizedBox(
                            width: 36,
                            height: 40,
                            child: Center(
                              child: EditorIcon(EditorGlyph.plus, size: 20),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: rows.isEmpty
                      ? const SingleChildScrollView(
                          child: EditorEmptyState(
                            icon: EditorGlyph.layers,
                            title: 'Tu lienzo empieza aquí',
                            description:
                                'Añade una forma o un texto para empezar.',
                          ),
                        )
                      : _AnimatedLayerTree(
                          rows: rows,
                          rowBuilder: (context, row) {
                            return _LayerTile(
                              key: ValueKey(row.node.id),
                              node: row.node,
                              controller: controller,
                              depth: row.depth,
                              parentVisible: row.parentVisible,
                              parentLocked: row.parentLocked,
                              selected: controller.selectedNodeIds.contains(
                                row.node.id,
                              ),
                              expanded: _expandedGroups.contains(row.node.id),
                              onToggleGroup: row.node is GroupNode
                                  ? () => _toggleGroup(row.node.id)
                                  : null,
                              onDragStarted: () {
                                controller.selectNode(row.node.id);
                                setState(() => _draggedNodeId = row.node.id);
                              },
                              onDragEnded: () {
                                if (mounted) {
                                  setState(() => _draggedNodeId = null);
                                }
                              },
                              onDropped: (nodeId) {
                                if (row.node is GroupNode) {
                                  if (controller.moveLayerIntoGroup(
                                    nodeId,
                                    row.node.id,
                                  )) {
                                    setState(
                                      () => _expandedGroups.add(row.node.id),
                                    );
                                  }
                                } else {
                                  controller.moveLayerAbove(
                                    nodeId,
                                    row.node.id,
                                  );
                                }
                              },
                            );
                          },
                        ),
                ),
                AnimatedSize(
                  duration: EditorShellStyle.quickMotion(context),
                  alignment: Alignment.bottomCenter,
                  child: canExtract
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                          child: DragTarget<String>(
                            onWillAcceptWithDetails: (details) =>
                                controller.document
                                    .locateNode(details.data)
                                    ?.parentNodeId !=
                                null,
                            onAcceptWithDetails: (details) =>
                                controller.moveLayerToRoot(details.data),
                            builder: (context, candidates, _) =>
                                AnimatedContainer(
                                  key: const Key('layers-root-drop-target'),
                                  duration: EditorShellStyle.quickMotion(
                                    context,
                                  ),
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: candidates.isEmpty
                                        ? colors.control
                                        : Theme.of(context).colorScheme.primary
                                              .withValues(alpha: .2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Sacar del grupo',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  EditorMenuItem<_CreateLayer> _createItem(
    _CreateLayer action,
    EditorGlyph glyph,
    String label,
    String key,
  ) => EditorMenuItem(
    key: Key(key),
    value: action,
    child: Row(
      children: [
        EditorIcon(glyph, size: 19),
        const SizedBox(width: 13),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );

  void _toggleGroup(String groupId) {
    setState(() {
      if (!_expandedGroups.remove(groupId)) _expandedGroups.add(groupId);
    });
  }
}

final class _LayerTile extends StatefulWidget {
  const _LayerTile({
    required this.node,
    required this.controller,
    required this.depth,
    required this.parentVisible,
    required this.parentLocked,
    required this.selected,
    required this.expanded,
    required this.onDropped,
    required this.onDragStarted,
    required this.onDragEnded,
    this.onToggleGroup,
    super.key,
  });

  final DocumentNode node;
  final EditorController controller;
  final int depth;
  final bool parentVisible;
  final bool parentLocked;
  final bool selected;
  final bool expanded;
  final ValueChanged<String> onDropped;
  final VoidCallback onDragStarted;
  final VoidCallback onDragEnded;
  final VoidCallback? onToggleGroup;

  @override
  State<_LayerTile> createState() => _LayerTileState();
}

final class _LayerTileState extends State<_LayerTile> {
  bool _hovered = false;
  bool get _editingGesture =>
      widget.controller.isDragging && !widget.controller.isEditingAppearance;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    final node = widget.node;
    final locked = widget.parentLocked || node.locked;
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          details.data != node.id &&
          !_editingGesture &&
          !locked &&
          widget.controller.document.activeArtboard
                  .layerStateOf(details.data)
                  ?.locked ==
              false,
      onAcceptWithDetails: (details) => widget.onDropped(details.data),
      builder: (context, candidates, _) => Padding(
        key: Key('layer-${node.id}'),
        padding: const EdgeInsets.only(bottom: 3),
        child: LongPressDraggable<String>(
          data: node.id,
          maxSimultaneousDrags: locked ? 0 : 1,
          delay: const Duration(milliseconds: 260),
          onDragStarted: widget.onDragStarted,
          onDragEnd: (_) => widget.onDragEnded(),
          feedback: Material(
            color: colors.floating.withValues(alpha: .96),
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 230,
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    EditorIcon(nodeGlyph(node), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        node.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.text, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: .3,
            child: _row(context, colors, accent, false),
          ),
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              onSecondaryTapDown: (details) => showEditorNodeActions(
                context: context,
                controller: widget.controller,
                nodeId: node.id,
                anchor: details.globalPosition,
              ),
              child: _row(context, colors, accent, candidates.isNotEmpty),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    EditorPanelColors colors,
    Color accent,
    bool dropTarget,
  ) {
    final node = widget.node;
    final visible = widget.parentVisible && node.visible;
    final locked = widget.parentLocked || node.locked;
    final showActions = _hovered || widget.selected || locked || !visible;
    final foreground = widget.selected
        ? Theme.of(context).colorScheme.onPrimary
        : colors.text;
    return LayoutBuilder(
      builder: (context, constraints) => AnimatedContainer(
        duration: EditorShellStyle.quickMotion(context),
        curve: Curves.easeOutCubic,
        height:
            EditorLayerStyle.rowHeight +
            (MediaQuery.textScalerOf(context).scale(EditorLayerStyle.fontSize) *
                        1.4 +
                    12 -
                    EditorLayerStyle.rowHeight)
                .clamp(0.0, 100.0),
        decoration: BoxDecoration(
          color: widget.selected
              ? accent
              : dropTarget
              ? accent.withValues(alpha: .12)
              : _hovered
              ? colors.hover
              : Colors.transparent,
          borderRadius: BorderRadius.circular(EditorLayerStyle.rowRadius),
          border: Border.all(color: dropTarget ? accent : Colors.transparent),
        ),
        child: Semantics(
          selected: widget.selected,
          label:
              '${nodeTypeLabel(node)}: ${node.name}${locked ? ', bloqueada' : ''}${!visible ? ', oculta' : ''}',
          child: InkWell(
            onTap: () {
              final pressed = HardwareKeyboard.instance.logicalKeysPressed;
              final additive =
                  pressed.contains(LogicalKeyboardKey.controlLeft) ||
                  pressed.contains(LogicalKeyboardKey.controlRight);
              if (additive) {
                widget.controller.toggleNodeSelection(node.id);
              } else {
                widget.controller.selectNode(node.id);
              }
            },
            borderRadius: BorderRadius.circular(EditorLayerStyle.rowRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: EditorLayerStyle.rowHeight,
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  left:
                      5 +
                      (widget.depth * EditorLayerStyle.indent).clamp(
                        0.0,
                        (constraints.maxWidth - 180).clamp(0.0, 240),
                      ),
                  right: 8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 25,
                      child: node is GroupNode
                          ? IconButton(
                              key: Key('expand-group-${node.id}'),
                              tooltip: widget.expanded
                                  ? 'Contraer grupo'
                                  : 'Expandir grupo',
                              padding: EdgeInsets.zero,
                              onPressed: widget.onToggleGroup,
                              icon: AnimatedRotation(
                                turns: widget.expanded ? .25 : 0,
                                duration: EditorShellStyle.quickMotion(context),
                                child: const EditorIcon(
                                  EditorGlyph.chevron,
                                  size: 18,
                                ),
                              ),
                            )
                          : null,
                    ),
                    Icon(
                      switch (node) {
                        RectangleNode() => Icons.crop_square_rounded,
                        ShapeNode() => Icons.category_outlined,
                        TextNode() => Icons.title_rounded,
                        ImageNode() => Icons.image_outlined,
                        GroupNode() => Icons.folder_outlined,
                      },
                      size: EditorLayerStyle.iconSize,
                      color: widget.selected ? foreground : colors.muted,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        node.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.selected
                              ? foreground
                              : visible
                              ? colors.text
                              : colors.muted,
                          fontSize: EditorLayerStyle.fontSize,
                          fontWeight: widget.selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    IgnorePointer(
                      ignoring: !showActions,
                      child: AnimatedOpacity(
                        opacity: showActions ? 1 : 0,
                        duration: EditorShellStyle.quickMotion(context),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _LayerRowAction(
                              key: Key('layer-lock-${node.id}'),
                              icon: locked
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              color: foreground,
                              tooltip: widget.parentLocked
                                  ? 'Bloqueada por su grupo'
                                  : node.locked
                                  ? 'Desbloquear'
                                  : 'Bloquear',
                              onPressed:
                                  _editingGesture ||
                                      (widget.parentLocked && !node.locked)
                                  ? null
                                  : () => widget.controller.setNodeLocked(
                                      node.id,
                                      !node.locked,
                                    ),
                            ),
                            _LayerRowAction(
                              key: Key('layer-visibility-${node.id}'),
                              icon: visible
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: foreground,
                              tooltip: !widget.parentVisible
                                  ? 'Oculta por su grupo'
                                  : node.visible
                                  ? 'Ocultar'
                                  : 'Mostrar',
                              onPressed:
                                  _editingGesture ||
                                      (!widget.parentVisible && node.visible)
                                  ? null
                                  : () => widget.controller.setNodeVisible(
                                      node.id,
                                      !node.visible,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _LayerRow {
  const _LayerRow(
    this.node,
    this.depth, {
    this.parentVisible = true,
    this.parentLocked = false,
  });
  final DocumentNode node;
  final int depth;
  final bool parentVisible;
  final bool parentLocked;
}

/// A lazy tree projection. Only inserted/removed rows animate; changing a
/// property or selection keeps the existing row and its focus state.
final class _AnimatedLayerTree extends StatefulWidget {
  const _AnimatedLayerTree({required this.rows, required this.rowBuilder});

  final List<_LayerRow> rows;
  final Widget Function(BuildContext context, _LayerRow row) rowBuilder;

  @override
  State<_AnimatedLayerTree> createState() => _AnimatedLayerTreeState();
}

final class _AnimatedLayerTreeState extends State<_AnimatedLayerTree> {
  final _listKey = GlobalKey<AnimatedListState>();
  late final List<_LayerRow> _rows = List.of(widget.rows);

  @override
  void didUpdateWidget(_AnimatedLayerTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIds = widget.rows.map((row) => row.node.id).toSet();
    for (var index = _rows.length - 1; index >= 0; index--) {
      if (!nextIds.contains(_rows[index].node.id)) _remove(index);
    }
    for (var index = 0; index < widget.rows.length; index++) {
      final next = widget.rows[index];
      if (index < _rows.length && _rows[index].node.id == next.node.id) {
        _rows[index] = next;
        continue;
      }
      final oldIndex = _rows.indexWhere((row) => row.node.id == next.node.id);
      if (oldIndex >= 0) _remove(oldIndex);
      _rows.insert(index, next);
      _listKey.currentState?.insertItem(
        index,
        duration: EditorShellStyle.quickMotion(context),
      );
    }
  }

  void _remove(int index) {
    final removed = _rows.removeAt(index);
    _listKey.currentState?.removeItem(
      index,
      (context, animation) =>
          IgnorePointer(child: _transition(context, removed, animation)),
      duration: EditorShellStyle.quickMotion(context),
    );
  }

  Widget _transition(
    BuildContext context,
    _LayerRow row,
    Animation<double> animation,
  ) => SizeTransition(
    sizeFactor: animation,
    alignment: Alignment.topCenter,
    child: FadeTransition(
      opacity: animation,
      child: widget.rowBuilder(context, row),
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedList(
    key: _listKey,
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
    initialItemCount: _rows.length,
    itemBuilder: (context, index, animation) =>
        _transition(context, _rows[index], animation),
  );
}

List<_LayerRow> _visibleRows(
  List<DocumentNode> nodes, {
  required Set<String> expandedGroups,
  int depth = 0,
  bool parentVisible = true,
  bool parentLocked = false,
}) {
  final rows = <_LayerRow>[];
  for (final node in nodes.reversed) {
    rows.add(
      _LayerRow(
        node,
        depth,
        parentVisible: parentVisible,
        parentLocked: parentLocked,
      ),
    );
    if (node case GroupNode(:final children)
        when expandedGroups.contains(node.id)) {
      rows.addAll(
        _visibleRows(
          children,
          expandedGroups: expandedGroups,
          depth: depth + 1,
          parentVisible: parentVisible && node.visible,
          parentLocked: parentLocked || node.locked,
        ),
      );
    }
  }
  return rows;
}

Iterable<String> _groupIds(List<DocumentNode> nodes) sync* {
  for (final node in nodes) {
    if (node case GroupNode(:final children)) {
      yield node.id;
      yield* _groupIds(children);
    }
  }
}

final class _LayerRowAction extends StatelessWidget {
  const _LayerRowAction({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    height: 32,
    child: IconButton(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 28, height: 32),
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(
        icon,
        size: 16,
        color: onPressed == null ? color.withValues(alpha: .45) : color,
      ),
    ),
  );
}
