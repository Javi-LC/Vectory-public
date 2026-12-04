import 'package:flutter/material.dart';

import '../application/editor_controller.dart';
import '../application/editor_workspace.dart';
import 'editor_menu.dart';
import 'editor_shell_style.dart';
import 'window_chrome.dart';

enum EditorTabAction { duplicate, close, closeOthers, closeRight, closeAll }

/// Lab tab dimensions and close-slot hover contract; real sessions are keyed by
/// controller identity, not by name (two projects may have the same title).
final class EditorDocumentTabs extends StatefulWidget {
  const EditorDocumentTabs({
    required this.workspace,
    required this.onClose,
    super.key,
  });
  final EditorWorkspace workspace;
  final ValueChanged<EditorController> onClose;

  @override
  State<EditorDocumentTabs> createState() => _EditorDocumentTabsState();
}

final class _EditorDocumentTabsState extends State<EditorDocumentTabs> {
  final GlobalKey<AnimatedListState> _listKey = GlobalKey();
  final ScrollController _scroll = ScrollController();
  late final List<EditorController> _items = [...widget.workspace.tabs];
  late EditorController? _lastActive = widget.workspace.active;
  double? _layoutWidth;

  @override
  void initState() {
    super.initState();
    widget.workspace.addListener(_sync);
  }

  void _sync() {
    final next = widget.workspace.tabs;
    final duration = EditorShellStyle.motion(context);
    final navigationChanged =
        _lastActive != widget.workspace.active ||
        next.length != _items.length ||
        next.any((tab) => !_items.contains(tab));
    _lastActive = widget.workspace.active;
    for (var i = _items.length - 1; i >= 0; i--) {
      if (next.contains(_items[i])) continue;
      final removed = _items.removeAt(i);
      _listKey.currentState?.removeItem(
        i,
        (_, animation) => _animatedTab(removed, animation, interactive: false),
        duration: duration,
      );
    }
    for (var i = 0; i < next.length; i++) {
      if (_items.contains(next[i])) continue;
      _items.insert(i, next[i]);
      _listKey.currentState?.insertItem(i, duration: duration);
    }
    if (mounted) setState(() {});
    if (navigationChanged) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _ensureActiveVisible(),
      );
      // A newly inserted tab initially has zero extent. Re-evaluate after its
      // local animation, when the scroll extent contains the complete tab.
      Future<void>.delayed(duration, _ensureActiveVisible);
    }
  }

  void _ensureActiveVisible() {
    if (!mounted || !_scroll.hasClients) return;
    final active = widget.workspace.active;
    if (active == null) return;
    final index = _items.indexOf(active);
    if (index < 0) return;
    final position = _scroll.position;
    final start = index * 136.0;
    final end = start + 136;
    final target = start < position.pixels
        ? start
        : end > position.pixels + position.viewportDimension
        ? end - position.viewportDimension
        : position.pixels;
    final clamped = target.clamp(0.0, position.maxScrollExtent);
    if ((clamped - position.pixels).abs() < .5) return;
    _scroll.animateTo(
      clamped,
      duration: EditorShellStyle.motion(context),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    widget.workspace.removeListener(_sync);
    _scroll.dispose();
    super.dispose();
  }

  void _contextMenu(EditorController controller, Offset anchor) async {
    final action = await showEditorContextMenu<EditorTabAction>(
      context: context,
      anchor: anchor,
      items: [
        EditorContextMenuItem(
          value: EditorTabAction.duplicate,
          label: 'Duplicar pestaña',
          icon: 'lucide-copy',
        ),
        const EditorContextMenuDivider<EditorTabAction>(),
        for (final (action, label, shortcut) in const [
          (EditorTabAction.close, 'Cerrar pestaña', 'Ctrl+W'),
          (EditorTabAction.closeOthers, 'Cerrar las demás', null),
          (EditorTabAction.closeRight, 'Cerrar a la derecha', null),
          (EditorTabAction.closeAll, 'Cerrar todas', null),
        ])
          EditorContextMenuItem(
            value: action,
            label: label,
            icon: 'lucide-x',
            shortcut: shortcut,
          ),
      ],
    );
    if (!mounted || action == null) return;
    if (action == EditorTabAction.duplicate) {
      widget.workspace.duplicate(controller);
      return;
    }
    final tabs = widget.workspace.tabs;
    final targets = switch (action) {
      EditorTabAction.close => [controller],
      EditorTabAction.closeOthers =>
        tabs.where((tab) => tab != controller).toList(),
      EditorTabAction.closeRight =>
        tabs.skip(tabs.indexOf(controller) + 1).toList(),
      EditorTabAction.closeAll => tabs,
      _ => <EditorController>[],
    };
    // Closing tabs retains their sessions in Home. No unsaved work is deleted.
    for (final target in targets) {
      widget.onClose(target);
    }
  }

  Widget _animatedTab(
    EditorController controller,
    Animation<double> animation, {
    bool interactive = true,
  }) => SizeTransition(
    sizeFactor: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
    axis: Axis.horizontal,
    child: FadeTransition(
      opacity: animation,
      child: IgnorePointer(
        ignoring: !interactive,
        child: _DocumentTab(
          controller: controller,
          name: widget.workspace.home.projectName(controller),
          active: widget.workspace.active == controller,
          onTap: () => widget.workspace.activate(controller),
          onClose: () => widget.onClose(controller),
          onContextMenu: (anchor) => _contextMenu(controller, anchor),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (_layoutWidth != constraints.maxWidth) {
        _layoutWidth = constraints.maxWidth;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _ensureActiveVisible(),
        );
      }
      final overflow = _items.length * 136 + 42 > constraints.maxWidth;
      void scroll(int direction) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(
          (_scroll.offset + 136 * direction).clamp(
            0,
            _scroll.position.maxScrollExtent,
          ),
          duration: EditorShellStyle.motion(context),
          curve: Curves.easeOutCubic,
        );
      }

      final list = AnimatedList(
        key: _listKey,
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        initialItemCount: _items.length,
        physics: overflow
            ? const ClampingScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        itemBuilder: (_, index, animation) =>
            _animatedTab(_items[index], animation),
      );
      return Row(
        children: [
          if (overflow)
            _TabArrow(
              key: const Key('tab-scroll-left'),
              icon: Icons.chevron_left_rounded,
              onTap: () => scroll(-1),
            ),
          if (overflow)
            Expanded(child: list)
          else
            AnimatedContainer(
              width: _items.length * 136.0,
              height: 34,
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              child: list,
            ),
          if (overflow)
            _TabArrow(
              key: const Key('tab-scroll-right'),
              icon: Icons.chevron_right_rounded,
              onTap: () => scroll(1),
            ),
          Tooltip(
            message: 'Nuevo documento',
            child: InkWell(
              key: const Key('new-document-button'),
              onTap: () => widget.workspace.createDocument(),
              child: SizedBox(
                width: 42,
                height: 34,
                child: Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          if (!overflow)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: WindowChrome.available
                    ? (_) => WindowChrome.drag()
                    : null,
                onDoubleTap: WindowChrome.available
                    ? WindowChrome.toggleMaximize
                    : null,
                child: const SizedBox.expand(),
              ),
            ),
        ],
      );
    },
  );
}

final class _TabArrow extends StatelessWidget {
  const _TabArrow({required this.icon, required this.onTap, super.key});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: SizedBox(width: 24, height: 34, child: Icon(icon, size: 18)),
  );
}

final class _DocumentTab extends StatefulWidget {
  const _DocumentTab({
    required this.controller,
    required this.name,
    required this.active,
    required this.onTap,
    required this.onClose,
    required this.onContextMenu,
  });
  final EditorController controller;
  final String name;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final ValueChanged<Offset> onContextMenu;
  @override
  State<_DocumentTab> createState() => _DocumentTabState();
}

final class _DocumentTabState extends State<_DocumentTab> {
  bool _hovered = false;
  bool _closeHovered = false;
  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final dirty = widget.controller.hasUnsavedChanges;
    final showClose = _closeHovered || (widget.active && !dirty);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _closeHovered = false;
      }),
      child: GestureDetector(
        onTap: widget.onTap,
        onSecondaryTapDown: (details) =>
            widget.onContextMenu(details.globalPosition),
        onLongPressStart: (details) =>
            widget.onContextMenu(details.globalPosition),
        child: AnimatedContainer(
          key: widget.active
              ? const Key('active-document-tab')
              : ValueKey(widget.controller.document.id),
          duration: EditorShellStyle.quickMotion(context),
          width: 136,
          height: 34,
          padding: const EdgeInsets.only(left: 15, right: 7),
          color: widget.active
              ? colors.panel
              : _hovered
              ? colors.canvas
              : const Color(0xff050506),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: widget.active
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: widget.active ? colors.text : colors.muted,
                  ),
                ),
              ),
              SizedBox(
                width: 28,
                height: 34,
                child: MouseRegion(
                  key: ValueKey(
                    'document-close-slot-${widget.controller.document.id}',
                  ),
                  onEnter: (_) => setState(() => _closeHovered = true),
                  onExit: (_) => setState(() => _closeHovered = false),
                  child: AnimatedSwitcher(
                    duration: EditorShellStyle.quickMotion(context),
                    child: showClose
                        ? Tooltip(
                            message: 'Cerrar pestaña',
                            child: InkWell(
                              key: ValueKey(
                                'close-document-${widget.controller.document.id}',
                              ),
                              onTap: widget.onClose,
                              child: const Center(
                                child: Icon(Icons.close_rounded, size: 15),
                              ),
                            ),
                          )
                        : dirty
                        ? Center(
                            child: Tooltip(
                              message: 'Cambios sin guardar',
                              child: Container(
                                key: widget.active
                                    ? const Key('unsaved-indicator')
                                    : ValueKey(
                                        'unsaved-${widget.controller.document.id}',
                                      ),
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: colors.muted,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
