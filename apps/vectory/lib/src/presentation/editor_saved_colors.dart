import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/library/fill_library.dart';
import '../application/fill_library_controller.dart';
import '../rendering/fill_gradient.dart';
import 'editor_shell_style.dart';
import 'editor_menu.dart';

class EditorSavedColorsSection extends StatefulWidget {
  const EditorSavedColorsSection({
    super.key,
    required this.currentColor,
    required this.expanded,
    required this.onExpand,
    required this.onColorSelected,
    required this.library,
    required this.readCurrentFill,
  });

  final SavedFill currentColor;
  final FillLibraryController library;
  final ValueGetter<SavedFill> readCurrentFill;
  final bool expanded;
  final VoidCallback onExpand;
  final ValueChanged<SavedFill> onColorSelected;

  @override
  State<EditorSavedColorsSection> createState() =>
      _EditorSavedColorsSectionState();
}

class _EditorSavedColorsSectionState extends State<EditorSavedColorsSection> {
  late int _nextId;
  late final List<_ColorFolder> _folders;
  late final List<SavedFill> _recents;
  late String _selectedFolderId;
  _ColorFolder? _openFolder;
  bool _reorderMode = false;
  List<_ColorFolder>? _folderOrderBeforeDrag;
  bool _folderDragPreviewed = false;
  final GlobalKey _folderGridKey = GlobalKey();
  Timer? _hoverTimer;
  String? _hoverFolderId;

  @override
  void initState() {
    super.initState();
    final initial = widget.library.library;
    _nextId = initial.nextId;
    _recents = initial.recents.toList();
    _folders = [
      for (final folder in initial.folders)
        _ColorFolder(folder.id, folder.name, folder.fills.toList()),
    ];
    _selectedFolderId = _folders.first.id;
  }

  void _persist({bool history = true}) {
    final accepted = widget.library.replace(
      recordHistory: history,
      nextId: _nextId,
      folders: [
        for (final folder in _folders)
          FillFolder(id: folder.id, name: folder.name, fills: folder.colors),
      ],
      recents: _recents,
    );
    if (!accepted) {
      final snapshot = widget.library.library;
      setState(() {
        _nextId = snapshot.nextId;
        _folders
          ..clear()
          ..addAll([
            for (final folder in snapshot.folders)
              _ColorFolder(folder.id, folder.name, folder.fills.toList()),
          ]);
        _recents
          ..clear()
          ..addAll(snapshot.recents);
        _selectedFolderId = _folders.first.id;
        _openFolder = null;
      });
    }
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    super.dispose();
  }

  _ColorFolder get _selectedFolder => _folders.firstWhere(
    (folder) => folder.id == _selectedFolderId,
    orElse: () => _folders.first,
  );

  void _remember(SavedFill color) {
    _recents.removeWhere((recent) => recent == color);
    _recents.insert(0, color);
    if (_recents.length > 6) _recents.removeLast();
  }

  void _saveColor() {
    final fill = widget.readCurrentFill();
    setState(() {
      _selectedFolder.colors.add(fill);
      _remember(fill);
    });
    _persist();
    if (!widget.expanded) widget.onExpand();
  }

  Future<void> _createFolder() async {
    final name = await _askFolderName('Nueva carpeta');
    if (name == null || !mounted) return;
    final folder = _ColorFolder('folder-${_nextId++}', name, []);
    setState(() {
      _folders.add(folder);
      _selectedFolderId = folder.id;
      _openFolder = folder;
    });
    _persist();
  }

  Future<String?> _askFolderName(String initialValue) async {
    final box = context.findRenderObject() as RenderBox?;
    return showEditorMenu<String>(
      context: context,
      anchor: box?.localToGlobal(Offset.zero) ?? const Offset(24, 160),
      width: 270,
      items: [
        EditorMenuItem<String>(
          enabled: false,
          height: 130,
          child: _FolderNameForm(initialValue: initialValue),
        ),
      ],
    );
  }

  void _placeFolder(
    _ColorFolder dragged,
    _ColorFolder target, {
    required bool after,
  }) {
    if (identical(dragged, target)) return;
    final next = List<_ColorFolder>.from(_folders)..remove(dragged);
    final targetIndex = next.indexOf(target);
    if (targetIndex < 0) return;
    next.insert(targetIndex + (after ? 1 : 0), dragged);
    final unchanged = List.generate(
      next.length,
      (index) => identical(next[index], _folders[index]),
    ).every((same) => same);
    if (unchanged) return;
    setState(() {
      _folderDragPreviewed = true;
      _folders
        ..clear()
        ..addAll(next);
    });
  }

  void _placeFolderAtSlot(
    _ColorFolder dragged,
    Offset globalPosition,
    double size,
    double gap,
  ) {
    final renderBox =
        _folderGridKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final local = renderBox.globalToLocal(globalPosition);
    final column = (local.dx / (size + gap)).floor().clamp(0, 2);
    final row = (local.dy / (size + gap))
        .floor()
        .clamp(0, math.max(0, (_folders.length - 1) ~/ 3))
        .toInt();
    final slot = (row * 3 + column).clamp(0, _folders.length - 1).toInt();
    final current = _folders.indexOf(dragged);
    if (current < 0 || current == slot) return;
    final next = List<_ColorFolder>.from(_folders)..remove(dragged);
    next.insert(slot.clamp(0, next.length), dragged);
    setState(() {
      _folderDragPreviewed = true;
      _folders
        ..clear()
        ..addAll(next);
    });
  }

  void _beginFolderDrag() {
    _folderOrderBeforeDrag = List<_ColorFolder>.from(_folders);
    _folderDragPreviewed = false;
  }

  void _finishFolderDrag(DraggableDetails details) {
    if (!details.wasAccepted &&
        !_folderDragPreviewed &&
        _folderOrderBeforeDrag != null) {
      setState(() {
        _folders
          ..clear()
          ..addAll(_folderOrderBeforeDrag!);
      });
    }
    _folderOrderBeforeDrag = null;
    _folderDragPreviewed = false;
    _persist();
  }

  void _reorderColor(_ColorDrag drag, int beforeIndex) {
    setState(() {
      drag.source.colors.removeAt(drag.index);
      var target = beforeIndex;
      if (identical(drag.source, _openFolder) && drag.index < beforeIndex) {
        target -= 1;
      }
      _openFolder!.colors.insert(
        target.clamp(0, _openFolder!.colors.length),
        drag.color,
      );
    });
    _persist();
  }

  void _moveColorToFolder(_ColorDrag drag, _ColorFolder target) {
    setState(() {
      drag.source.colors.removeAt(drag.index);
      target.colors.add(drag.color);
      _openFolder = target;
      _selectedFolderId = target.id;
    });
    _cancelFolderHover();
    _persist();
  }

  void _startFolderHover(_ColorFolder folder) {
    if (_hoverFolderId == folder.id) return;
    _cancelFolderHover();
    _hoverFolderId = folder.id;
    _hoverTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _hoverFolderId != folder.id) return;
      setState(() {
        _openFolder = folder;
        _selectedFolderId = folder.id;
      });
    });
  }

  void _cancelFolderHover() {
    _hoverTimer?.cancel();
    _hoverTimer = null;
    _hoverFolderId = null;
  }

  Future<void> _showFolderMenu(
    BuildContext context,
    _ColorFolder folder,
    Offset position,
  ) async {
    final action = await showEditorContextMenu<_FolderAction>(
      context: context,
      anchor: position,
      width: 252,
      items: [
        EditorContextMenuItem(
          value: _FolderAction.move,
          icon: 'move',
          label: 'Mover carpetas',
        ),
        EditorContextMenuItem(
          value: _FolderAction.rename,
          icon: 'lucide-pencil',
          label: 'Cambiar nombre',
        ),
        EditorContextMenuItem(
          value: _FolderAction.duplicate,
          icon: 'lucide-copy',
          label: 'Duplicar carpeta',
        ),
        const EditorContextMenuDivider<_FolderAction>(),
        EditorContextMenuItem(
          value: _FolderAction.delete,
          enabled: _folders.length > 1,
          icon: 'lucide-trash',
          label: 'Eliminar carpeta',
          destructive: true,
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _FolderAction.move:
        setState(() {
          _openFolder = null;
          _reorderMode = true;
        });
      case _FolderAction.rename:
        final name = await _askFolderName(folder.name);
        if (name != null && mounted) setState(() => folder.name = name);
      case _FolderAction.duplicate:
        setState(() {
          final copy = _ColorFolder(
            'folder-${_nextId++}',
            'Copia de ${folder.name}',
            List<SavedFill>.from(folder.colors),
          );
          _folders.insert(_folders.indexOf(folder) + 1, copy);
        });
      case _FolderAction.delete:
        if (_folders.length <= 1) return;
        setState(() {
          _folders.remove(folder);
          if (identical(_openFolder, folder)) _openFolder = null;
          if (_selectedFolderId == folder.id) {
            _selectedFolderId = _folders.first.id;
          }
        });
    }
    _persist();
  }

  Future<void> _showFillMenu(
    _ColorFolder folder,
    int index,
    Offset position,
  ) async {
    final action = await showEditorContextMenu<String>(
      context: context,
      anchor: position,
      items: [
        for (final target in _folders.where((target) => target != folder))
          EditorContextMenuItem(
            value: target.id,
            icon: 'lucide-folder',
            label: 'Mover a ${target.name}',
          ),
        if (_folders.length > 1) const EditorContextMenuDivider<String>(),
        EditorContextMenuItem(
          value: 'delete',
          icon: 'lucide-trash',
          label: 'Eliminar relleno',
          destructive: true,
        ),
      ],
    );
    if (!mounted || action == null) return;
    setState(() {
      final fill = folder.colors.removeAt(index);
      if (action != 'delete') {
        _folders.firstWhere((target) => target.id == action).colors.add(fill);
      }
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 9),
        _SaveColorRow(
          color: widget.currentColor,
          selected: _selectedFolder,
          folders: _folders,
          onFolderSelected: (folder) =>
              setState(() => _selectedFolderId = folder.id),
          onSave: _saveColor,
        ),
        const SizedBox(height: 8),
        Container(
          key: const ValueKey('saved-colors-card'),
          decoration: BoxDecoration(
            color: EditorShellStyle.colorsOf(context).floating,
            border: Border.all(color: const Color(0xff39393e)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              _LibraryHeader(
                expanded: widget.expanded,
                onTap: widget.onExpand,
                onUndo: widget.library.canUndo
                    ? () {
                        widget.library.undo();
                        setState(() {
                          final snapshot = widget.library.library;
                          _folders
                            ..clear()
                            ..addAll([
                              for (final folder in snapshot.folders)
                                _ColorFolder(
                                  folder.id,
                                  folder.name,
                                  folder.fills.toList(),
                                ),
                            ]);
                          _recents
                            ..clear()
                            ..addAll(snapshot.recents);
                          _selectedFolderId = _folders.first.id;
                          _openFolder = null;
                        });
                      }
                    : null,
              ),
              if (widget.expanded) ...[
                const Divider(height: 1, color: Color(0xff36363b)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 12, 11, 14),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOutCubic,
                    child: _openFolder == null
                        ? _buildLibraryHome()
                        : _buildOpenFolder(_openFolder!),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.expanded) const SizedBox(height: 18),
      ],
    );
  }

  Widget _buildLibraryHome() {
    return Column(
      key: const ValueKey('saved-colors-desktop'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RecentColors(
          colors: _recents,
          onSelected: (color) {
            setState(() => _remember(color));
            _persist(history: false);
            widget.onColorSelected(color);
          },
        ),
        const SizedBox(height: 15),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 10.0;
            final size = (constraints.maxWidth - gap * 2) / 3;
            if (_reorderMode) {
              final rows = (_folders.length / 3).ceil();
              return DragTarget<_ColorFolder>(
                onWillAcceptWithDetails: (_) => true,
                onMove: (details) =>
                    _placeFolderAtSlot(details.data, details.offset, size, gap),
                onAcceptWithDetails: (details) =>
                    _placeFolderAtSlot(details.data, details.offset, size, gap),
                builder: (context, candidates, rejects) => SizedBox(
                  key: _folderGridKey,
                  height: rows * size + math.max(0, rows - 1) * gap,
                  child: Stack(
                    children: [
                      for (var index = 0; index < _folders.length; index++)
                        AnimatedPositioned(
                          key: ValueKey(
                            'folder-position-${_folders[index].id}',
                          ),
                          duration: const Duration(milliseconds: 190),
                          curve: Curves.easeOutCubic,
                          left: (index % 3) * (size + gap),
                          top: (index ~/ 3) * (size + gap),
                          width: size,
                          height: size,
                          child: _buildFolderEntry(
                            context,
                            _folders[index],
                            size,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final folder in _folders)
                  _buildFolderEntry(context, folder, size),
                _NewFolderTile(size: size, onTap: _createFolder),
              ],
            );
          },
        ),
        if (_reorderMode) ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: FilledButton(
              key: const ValueKey('finish-folder-reorder'),
              onPressed: () => setState(() => _reorderMode = false),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text(
                'Listo',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFolderEntry(
    BuildContext context,
    _ColorFolder folder,
    double size,
  ) {
    return _FolderDropTarget(
      folder: folder,
      size: size,
      reordering: _reorderMode,
      onOpen: () {
        if (_reorderMode) return;
        setState(() {
          _openFolder = folder;
          _selectedFolderId = folder.id;
        });
      },
      onFolderMoved: (dragged, after) =>
          _placeFolder(dragged, folder, after: after),
      onFolderDropped: (dragged, after) =>
          _placeFolder(dragged, folder, after: after),
      onContextMenu: (position) => _showFolderMenu(context, folder, position),
      child: _reorderMode
          ? _WobblingFolder(
              key: ValueKey('wobbling-${folder.id}'),
              folder: folder,
              size: size,
              onDragStarted: _beginFolderDrag,
              onDragEnd: _finishFolderDrag,
            )
          : _FolderTile(folder: folder, size: size),
    );
  }

  Widget _buildOpenFolder(_ColorFolder folder) {
    return Column(
      key: ValueKey('open-${folder.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Volver a carpetas',
              onPressed: () => setState(() => _openFolder = null),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
            ),
            Expanded(
              child: _FadeOverflowText(
                folder.name,
                style: const TextStyle(
                  color: Color(0xffe3e3e6),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${folder.colors.length} rellenos',
              style: const TextStyle(color: Color(0xff85858c), fontSize: 9),
            ),
          ],
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _folders.length,
            separatorBuilder: (context, index) => const SizedBox(width: 7),
            itemBuilder: (context, index) {
              final destination = _folders[index];
              return _FolderDestination(
                key: ValueKey('library-destination-${destination.id}'),
                folder: destination,
                selected: identical(folder, destination),
                onOpen: () => setState(() {
                  _openFolder = destination;
                  _selectedFolderId = destination.id;
                }),
                onContextMenu: (position) =>
                    _showFolderMenu(context, destination, position),
                onHover: () => _startFolderHover(destination),
                onLeave: _cancelFolderHover,
                onAccept: (drag) => _moveColorToFolder(drag, destination),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (folder.colors.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Guarda un color o gradiente en esta carpeta.',
              style: TextStyle(fontSize: 11),
            ),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var index = 0; index < folder.colors.length; index++)
              _FolderColorTarget(
                key: ValueKey('library-fill-${folder.id}-$index'),
                color: folder.colors[index],
                size: 44,
                onContextMenu: (position) =>
                    _showFillMenu(folder, index, position),
                onSelected: () {
                  setState(() => _remember(folder.colors[index]));
                  _persist(history: false);
                  widget.onColorSelected(folder.colors[index]);
                },
                onDropped: (drag) => _reorderColor(drag, index),
                drag: _ColorDrag(folder.colors[index], folder, index),
              ),
          ],
        ),
      ],
    );
  }
}

class _SaveColorRow extends StatelessWidget {
  const _SaveColorRow({
    required this.color,
    required this.selected,
    required this.folders,
    required this.onFolderSelected,
    required this.onSave,
  });

  final SavedFill color;
  final _ColorFolder selected;
  final List<_ColorFolder> folders;
  final ValueChanged<_ColorFolder> onFolderSelected;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.fromLTRB(7, 5, 5, 5),
      decoration: BoxDecoration(
        color: EditorShellStyle.colorsOf(context).control,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            height: 36,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _solid(color),
                  gradient: _gradient(color),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xff44444a)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Theme(
              data: Theme.of(context).copyWith(
                hoverColor: Colors.transparent,
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
              ),
              child: EditorMenuButton<_ColorFolder>(
                tooltip: 'Elegir carpeta',
                onSelected: onFolderSelected,
                width: 252,
                itemBuilder: (context) => [
                  for (final folder in folders)
                    EditorMenuItem(
                      value: folder,
                      child: _FolderPopupRow(
                        folder: folder,
                        selected: identical(folder, selected),
                      ),
                    ),
                ],
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: EditorShellStyle.colorsOf(context).panel,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      _MiniFolderPreview(folder: selected, size: 19),
                      const SizedBox(width: 7),
                      Expanded(
                        child: _FadeOverflowText(
                          selected.name,
                          style: const TextStyle(
                            color: Color(0xffc9c9ce),
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 13,
                        color: Color(0xff85858c),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          IconButton.filled(
            key: const Key('save-library-fill'),
            tooltip: 'Guardar en carpeta',
            onPressed: onSave,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            icon: Icon(
              Icons.save_rounded,
              size: 18,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderPopupRow extends StatelessWidget {
  const _FolderPopupRow({required this.folder, required this.selected});

  final _ColorFolder folder;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        children: [
          _MiniFolderPreview(folder: folder, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: _FadeOverflowText(
              folder.name,
              style: const TextStyle(
                color: Color(0xffeeeeef),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (selected)
            Icon(
              Icons.check_rounded,
              size: 16,
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: .6),
            ),
        ],
      ),
    );
  }
}

class _LibraryHeader extends StatelessWidget {
  const _LibraryHeader({
    required this.expanded,
    required this.onTap,
    this.onUndo,
  });
  final VoidCallback? onUndo;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('saved-colors-button'),
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          gradient: const LinearGradient(
            colors: [Color(0xff28232f), Color(0xff1e1e21)],
          ),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Biblioteca de colores',
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(color: Color(0xffb8b8be), fontSize: 11),
              ),
            ),
            if (onUndo != null)
              IconButton(
                key: const Key('library-undo'),
                tooltip: 'Deshacer en biblioteca',
                onPressed: onUndo,
                icon: const Icon(Icons.undo, size: 16),
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
              ),
            Icon(
              expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: const Color(0xff9999a0),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentColors extends StatelessWidget {
  const _RecentColors({required this.colors, required this.onSelected});
  final List<SavedFill> colors;
  final ValueChanged<SavedFill> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final color in colors)
          Tooltip(
            message: color.gradient == null
                ? 'Color guardado'
                : 'Gradiente guardado',
            child: InkWell(
              onTap: () => onSelected(color),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _solid(color),
                  gradient: _gradient(color),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xff48484e)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FolderDropTarget extends StatelessWidget {
  const _FolderDropTarget({
    required this.folder,
    required this.size,
    required this.reordering,
    required this.onOpen,
    required this.onFolderMoved,
    required this.onFolderDropped,
    required this.onContextMenu,
    required this.child,
  });
  final _ColorFolder folder;
  final double size;
  final bool reordering;
  final VoidCallback onOpen;
  final void Function(_ColorFolder folder, bool after) onFolderMoved;
  final void Function(_ColorFolder folder, bool after) onFolderDropped;
  final ValueChanged<Offset> onContextMenu;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final targetKey = GlobalObjectKey('folder-drop-${folder.id}');

    bool isAfter(Offset globalPosition) {
      final renderBox =
          targetKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox == null) return false;
      return renderBox.globalToLocal(globalPosition).dx >=
          renderBox.size.width / 2;
    }

    final content = GestureDetector(
      onTap: onOpen,
      onSecondaryTapDown: reordering
          ? null
          : (details) => onContextMenu(details.globalPosition),
      onLongPressStart: reordering
          ? null
          : (details) => onContextMenu(details.globalPosition),
      child: SizedBox(key: targetKey, width: size, height: size, child: child),
    );

    if (reordering) return content;

    return DragTarget<_ColorFolder>(
      onWillAcceptWithDetails: (details) => !identical(details.data, folder),
      onMove: (details) => onFolderMoved(details.data, isAfter(details.offset)),
      onAcceptWithDetails: (details) =>
          onFolderDropped(details.data, isAfter(details.offset)),
      builder: (context, candidates, rejects) => AnimatedScale(
        duration: const Duration(milliseconds: 100),
        scale: candidates.isNotEmpty ? .94 : 1,
        child: AnimatedScale(duration: Duration.zero, scale: 1, child: content),
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({required this.folder, required this.size});
  final _ColorFolder folder;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('color-folder-${folder.id}'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: EditorShellStyle.colorsOf(context).control,
        border: Border.all(color: const Color(0xff4a4a51)),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: math.min(folder.colors.length, 4),
                itemBuilder: (context, index) {
                  final hidden = folder.colors.length - 4;
                  final showCount = index == 3 && hidden > 0;
                  return FractionallySizedBox(
                    widthFactor: .8,
                    heightFactor: .8,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: showCount
                            ? Color.lerp(
                                _solid(folder.colors[index]),
                                Colors.black,
                                .46,
                              )
                            : _solid(folder.colors[index]),
                        gradient: showCount
                            ? null
                            : _gradient(folder.colors[index]),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: showCount
                          ? Text(
                              '+$hidden',
                              style: const TextStyle(
                                color: Color(0xffb9b9bf),
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                    ),
                  );
                },
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(12),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x0028282c),
                    Color(0xee28282c),
                    Color(0xff28282c),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 9,
            right: 9,
            bottom: 7,
            height: 11,
            child: _FadeOverflowText(
              folder.name,
              style: const TextStyle(color: Color(0xffb4b4ba), fontSize: 8),
            ),
          ),
        ],
      ),
    );
  }
}

class _WobblingFolder extends StatefulWidget {
  const _WobblingFolder({
    super.key,
    required this.folder,
    required this.size,
    required this.onDragStarted,
    required this.onDragEnd,
  });

  final _ColorFolder folder;
  final double size;
  final VoidCallback onDragStarted;
  final ValueChanged<DraggableDetails> onDragEnd;

  @override
  State<_WobblingFolder> createState() => _WobblingFolderState();
}

class _WobblingFolderState extends State<_WobblingFolder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _angle;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _angle = Tween<double>(
      begin: -.012,
      end: .012,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _controller.value = (widget.folder.id.hashCode.abs() % 100) / 100;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = .5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tile = _FolderTile(folder: widget.folder, size: widget.size);
    return Draggable<_ColorFolder>(
      data: widget.folder,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: widget.onDragStarted,
      onDragEnd: widget.onDragEnd,
      feedback: Material(
        color: Colors.transparent,
        child: Transform.translate(
          offset: Offset(-widget.size / 2, -widget.size / 2),
          child: Opacity(opacity: .88, child: tile),
        ),
      ),
      childWhenDragging: Opacity(opacity: .22, child: tile),
      child: AnimatedBuilder(
        animation: _angle,
        child: tile,
        builder: (context, child) =>
            Transform.rotate(angle: _angle.value, child: child),
      ),
    );
  }
}

class _MiniFolderPreview extends StatelessWidget {
  const _MiniFolderPreview({required this.folder, required this.size});
  final _ColorFolder folder;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: const Color(0xff343438),
        borderRadius: BorderRadius.circular(5),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 1,
          mainAxisSpacing: 1,
        ),
        itemCount: math.min(folder.colors.length, 4),
        itemBuilder: (context, index) => DecoratedBox(
          decoration: BoxDecoration(
            color: _solid(folder.colors[index]),
            gradient: _gradient(folder.colors[index]),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

class _FolderDestination extends StatelessWidget {
  const _FolderDestination({
    super.key,
    required this.folder,
    required this.selected,
    required this.onOpen,
    required this.onContextMenu,
    required this.onHover,
    required this.onLeave,
    required this.onAccept,
  });
  final _ColorFolder folder;
  final bool selected;
  final VoidCallback onOpen;
  final ValueChanged<Offset> onContextMenu;
  final VoidCallback onHover;
  final VoidCallback onLeave;
  final ValueChanged<_ColorDrag> onAccept;

  @override
  Widget build(BuildContext context) {
    return DragTarget<_ColorDrag>(
      onWillAcceptWithDetails: (details) {
        if (!identical(details.data.source, folder)) onHover();
        return !identical(details.data.source, folder);
      },
      onMove: (_) => onHover(),
      onLeave: (_) => onLeave(),
      onAcceptWithDetails: (details) => onAccept(details.data),
      builder: (context, candidates, rejects) => GestureDetector(
        key: ValueKey('folder-destination-${folder.id}'),
        onTap: onOpen,
        onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
        onLongPressStart: (details) => onContextMenu(details.globalPosition),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: candidates.isNotEmpty
                ? const Color(0xff3a2d4e)
                : const Color(0xff26262a),
            border: Border.all(
              color: selected
                  ? const Color(0xff9b72e6)
                  : const Color(0xff414147),
            ),
            borderRadius: BorderRadius.circular(9),
          ),
          child: _MiniFolderPreview(folder: folder, size: 38),
        ),
      ),
    );
  }
}

class _FolderColorTarget extends StatelessWidget {
  const _FolderColorTarget({
    super.key,
    required this.color,
    required this.size,
    required this.onSelected,
    required this.onDropped,
    required this.drag,
    required this.onContextMenu,
  });
  final SavedFill color;
  final double size;
  final VoidCallback onSelected;
  final ValueChanged<_ColorDrag> onDropped;
  final _ColorDrag drag;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    return DragTarget<_ColorDrag>(
      onWillAcceptWithDetails: (details) =>
          !(identical(details.data.source, drag.source) &&
              details.data.index == drag.index),
      onAcceptWithDetails: (details) => onDropped(details.data),
      builder: (context, candidates, rejects) => LongPressDraggable<_ColorDrag>(
        data: drag,
        feedback: Material(
          color: Colors.transparent,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: _solid(color),
              gradient: _gradient(color),
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 10),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(
          opacity: .22,
          child: _colorTile(candidates.isNotEmpty),
        ),
        child: Stack(
          children: [
            GestureDetector(
              onSecondaryTapDown: (event) =>
                  onContextMenu(event.globalPosition),
              child: InkWell(
                onTap: onSelected,
                child: _colorTile(candidates.isNotEmpty),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Builder(
                builder: (context) => InkWell(
                  key: ValueKey(
                    'library-fill-menu-${drag.source.id}-${drag.index}',
                  ),
                  onTap: () {
                    final box = context.findRenderObject() as RenderBox;
                    onContextMenu(box.localToGlobal(Offset.zero));
                  },
                  child: const SizedBox(
                    width: 18,
                    height: 18,
                    child: Icon(
                      Icons.more_horiz,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorTile(bool highlighted) => AnimatedContainer(
    duration: const Duration(milliseconds: 100),
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: _solid(color),
      gradient: _gradient(color),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: highlighted ? const Color(0xffc4a7f8) : const Color(0xff49494f),
        width: highlighted ? 2 : 1,
      ),
    ),
  );
}

class _NewFolderTile extends StatefulWidget {
  const _NewFolderTile({required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  State<_NewFolderTile> createState() => _NewFolderTileState();
}

class _NewFolderTileState extends State<_NewFolderTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('new-color-folder'),
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => CustomPaint(
            painter: _DashedFolderPainter(phase: _controller.value),
            child: const Center(
              child: Icon(
                Icons.create_new_folder_outlined,
                size: 24,
                color: Color(0xff8c8c93),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedFolderPainter extends CustomPainter {
  const _DashedFolderPainter({required this.phase});
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(13),
    );
    final path = Path()..addRRect(rect);
    final paint = Paint()
      ..color = const Color(0xff65656d)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      const dash = 7.0;
      const gap = 5.0;
      var distance = -phase * (dash + gap);
      while (distance < metric.length) {
        final start = math.max(0.0, distance);
        final end = math.min(metric.length, distance + dash);
        if (end > start) canvas.drawPath(metric.extractPath(start, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedFolderPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

enum _FolderAction { move, rename, duplicate, delete }

class _FadeOverflowText extends StatelessWidget {
  const _FadeOverflowText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final label = Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: style,
        );
        final fits = painter.width <= constraints.maxWidth;
        painter.dispose();
        if (fits) return label;
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Colors.white, Colors.white, Colors.transparent],
            stops: [0, .76, 1],
          ).createShader(bounds),
          child: label,
        );
      },
    );
  }
}

class _ColorFolder {
  _ColorFolder(this.id, this.name, this.colors);
  final String id;
  String name;
  final List<SavedFill> colors;
}

class _ColorDrag {
  const _ColorDrag(this.color, this.source, this.index);
  final SavedFill color;
  final _ColorFolder source;
  final int index;
}

Color _solid(SavedFill fill) => Color(fill.color.value);
Gradient? _gradient(SavedFill fill) => fill.gradient == null
    ? null
    : flutterFillGradient(fill.gradient!)
          .scale(((fill.color.value >> 24) & 255) / 255);

class _FolderNameForm extends StatefulWidget {
  const _FolderNameForm({required this.initialValue});
  final String initialValue;
  @override
  State<_FolderNameForm> createState() => _FolderNameFormState();
}

class _FolderNameFormState extends State<_FolderNameForm> {
  late final _name = TextEditingController(text: widget.initialValue);
  @override
  void initState() {
    super.initState();
    _name.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _name.text.length,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('library-folder-name'),
        controller: _name,
        autofocus: true,
        maxLength: 60,
        style: TextStyle(color: EditorShellStyle.colorsOf(context).text),
        decoration: const InputDecoration(
          labelText: 'Nombre de la carpeta',
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: const Text('Cancelar', style: TextStyle(fontSize: 12)),
            ),
          ),
          Expanded(
            child: TextButton(
              key: const Key('library-folder-submit'),
              onPressed: _submit,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: const Text('Guardar', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    ],
  );
}
