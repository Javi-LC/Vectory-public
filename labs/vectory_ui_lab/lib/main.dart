import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'design/ui_lab_design.dart';
import 'design/ui_lab_menu.dart';
import 'design/ui_lab_settings_dialog.dart';
import 'canvas_selection_demo.dart';
import 'home_page.dart';
import 'mobile_color_panel.dart';
import 'mobile_move_panel.dart';

void main() => runApp(const LayersUiLab());

const _windowChromeChannel = MethodChannel('vectory.ui_lab/window_chrome');

bool get _showsDesktopWindowChrome =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

bool get _showsTabKeyboardShortcuts =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

Future<void> _invokeWindowChrome(String method) async {
  if (!_showsDesktopWindowChrome) return;
  await _windowChromeChannel.invokeMethod<void>(method);
}

class LayersUiLab extends StatefulWidget {
  const LayersUiLab({
    super.key,
    this.settingsController,
    this.themeCatalog,
    this.settingsCatalog,
  });

  final UiLabSettingsController? settingsController;
  final UiLabThemeCatalog? themeCatalog;
  final UiLabSettingsCatalog? settingsCatalog;

  @override
  State<LayersUiLab> createState() => _LayersUiLabState();
}

class _LayersUiLabState extends State<LayersUiLab> {
  late final UiLabSettingsController _settings;
  late final UiLabThemeCatalog _themes;
  late final UiLabSettingsCatalog _sections;

  @override
  void initState() {
    super.initState();
    _settings = widget.settingsController ?? UiLabSettingsController();
    _themes = widget.themeCatalog ?? UiLabThemeCatalog();
    _sections = widget.settingsCatalog ?? UiLabSettingsCatalog();
  }

  @override
  void dispose() {
    if (widget.settingsController == null) _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settings,
      builder: (context, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Vectory UI Lab',
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          scrollbars: false,
        ),
        theme: buildUiLabTheme(
          _themes.resolve(_settings.preferences.themeId),
          _settings.preferences,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations:
                _settings.preferences.reduceMotion ||
                MediaQuery.disableAnimationsOf(context),
          ),
          child: UiLabMotion(
            reduceMotion: _settings.preferences.reduceMotion,
            child: child!,
          ),
        ),
        home: Builder(
          builder: (appContext) => LayersPrototype(
            onOpenSettings: () => showDialog<void>(
              context: appContext,
              builder: (context) => UiLabSettingsDialog(
                controller: _settings,
                catalog: _sections,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum LayerKind { rectangle, text, vector, group }

const _padSensitivities = [0.1, 0.5, 1.0, 5.0, 10.0];

class LayerNode {
  LayerNode(
    this.id,
    this.name,
    this.kind, {
    this.children = const [],
    this.visible = true,
    this.locked = false,
  });

  final String id;
  String name;
  final LayerKind kind;
  List<LayerNode> children;
  bool visible;
  bool locked;

  bool get isGroup => kind == LayerKind.group;
}

class LayersPrototype extends StatefulWidget {
  const LayersPrototype({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  State<LayersPrototype> createState() => _LayersPrototypeState();
}

class _LayersPrototypeState extends State<LayersPrototype> {
  final HomeLabController _home = HomeLabController();
  // The Lab has no persistence yet; one sample is dirty so this state is visible.
  final Set<String> _dirtyDocuments = {'Brand board'};
  final List<String> _documents = [
    'Landing page',
    'Brand board',
    'Social post',
  ];
  int _activeDocument = -1;
  int _nextDocument = 1;

  void _markActiveDocumentChanged() {
    if (_activeDocument >= 0) {
      _dirtyDocuments.add(_documents[_activeDocument]);
    }
  }

  @override
  void dispose() {
    _home.dispose();
    super.dispose();
  }

  void _openHomeProject(HomeProject project) {
    setState(() {
      final existing = _documents.indexOf(project.name);
      if (existing >= 0) {
        _activeDocument = existing;
      } else {
        _documents.add(project.name);
        _activeDocument = _documents.length - 1;
      }
    });
  }

  final List<LayerNode> _roots = [
    LayerNode('rectangle', 'Rectangle', LayerKind.rectangle),
    LayerNode(
      'group',
      'Group',
      LayerKind.group,
      children: [
        LayerNode('vector-1', 'Vector', LayerKind.vector),
        LayerNode('vector-2', 'Vector', LayerKind.vector),
        LayerNode('vector-3', 'Vector', LayerKind.vector),
      ],
    ),
    LayerNode(
      'artwork',
      'Artwork',
      LayerKind.group,
      children: [
        LayerNode('headline', 'Headline', LayerKind.text),
        LayerNode(
          'details',
          'Details',
          LayerKind.group,
          children: [
            LayerNode('polygon', 'Polygon', LayerKind.vector),
            LayerNode('caption', 'Caption', LayerKind.text),
          ],
        ),
      ],
    ),
  ];

  final Set<String> _expanded = {'group', 'artwork', 'details'};
  final Set<String> _selected = {'vector-2'};
  String? _hovered;
  bool _multiSelectMode = false;
  int _nextId = 1;

  void _select(String id, {bool toggle = false}) {
    final modifier =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    setState(() {
      if (toggle || modifier || _multiSelectMode) {
        if (!_selected.add(id)) _selected.remove(id);
      } else {
        _selected
          ..clear()
          ..add(id);
      }
      if (_selected.length < 2 && !toggle && !modifier) {
        _multiSelectMode = false;
      }
    });
  }

  void _beginMultiSelect(String id) {
    setState(() {
      _multiSelectMode = true;
      _selected.add(id);
    });
  }

  void _toggleExpanded(String id) {
    setState(() {
      if (!_expanded.add(id)) _expanded.remove(id);
    });
  }

  LayerNode? _find(String id, [List<LayerNode>? source]) {
    for (final node in source ?? _roots) {
      if (node.id == id) return node;
      final child = _find(id, node.children);
      if (child != null) return child;
    }
    return null;
  }

  List<LayerNode>? _parentList(String id, [List<LayerNode>? source]) {
    final list = source ?? _roots;
    if (list.any((node) => node.id == id)) return list;
    for (final node in list) {
      final result = _parentList(id, node.children);
      if (result != null) return result;
    }
    return null;
  }

  bool _contains(LayerNode node, String id) {
    if (node.id == id) return true;
    return node.children.any((child) => _contains(child, id));
  }

  void _drop(String draggedId, String targetId) {
    if (draggedId == targetId) return;
    final dragged = _find(draggedId);
    final target = _find(targetId);
    if (dragged == null || target == null || _contains(dragged, targetId)) {
      return;
    }
    final from = _parentList(draggedId);
    final to = _parentList(targetId);
    if (from == null || to == null) return;

    setState(() {
      from.remove(dragged);
      if (target.isGroup) {
        target.children.add(dragged);
        _expanded.add(target.id);
      } else {
        final targetIndex = to.indexWhere((node) => node.id == targetId);
        to.insert(targetIndex < 0 ? to.length : targetIndex, dragged);
      }
      _markActiveDocumentChanged();
    });
  }

  void _create(LayerKind kind) {
    final label = kind == LayerKind.text ? 'Text' : 'Rectangle';
    final node = LayerNode('new-${_nextId++}', label, kind);
    setState(() {
      _roots.insert(0, node);
      _selected
        ..clear()
        ..add(node.id);
      _markActiveDocumentChanged();
    });
  }

  void _createVector(String shape) {
    final node = LayerNode('new-${_nextId++}', shape, LayerKind.vector);
    setState(() {
      _roots.insert(0, node);
      _selected
        ..clear()
        ..add(node.id);
      _markActiveDocumentChanged();
    });
  }

  void _clearSelection() => setState(_selected.clear);

  void _addMedia() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(milliseconds: 900),
        content: Text('El selector de medios se conectará más adelante.'),
      ),
    );
  }

  void _groupSelection() {
    if (_selected.length < 2) return;
    final parent = _parentList(_selected.first);
    if (parent == null || !_selected.every((id) => _parentList(id) == parent)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona capas del mismo nivel.')),
      );
      return;
    }
    final picked = parent.where((node) => _selected.contains(node.id)).toList();
    final firstIndex = parent.indexOf(picked.first);
    final group = LayerNode(
      'new-group-${_nextId++}',
      'Group',
      LayerKind.group,
      children: picked,
    );
    setState(() {
      parent.removeWhere((node) => _selected.contains(node.id));
      parent.insert(firstIndex, group);
      _expanded.add(group.id);
      _selected
        ..clear()
        ..add(group.id);
      _multiSelectMode = false;
      _markActiveDocumentChanged();
    });
  }

  void _openDocument() {
    setState(() {
      _documents.add('Untitled ${_nextDocument++}');
      _activeDocument = _documents.length - 1;
    });
  }

  void _closeDocument(int index) {
    setState(() {
      _documents.removeAt(index);
      if (_documents.isEmpty) {
        _activeDocument = -1;
      } else if (_activeDocument > index) {
        _activeDocument--;
      } else if (_activeDocument >= _documents.length) {
        _activeDocument = _documents.length - 1;
      }
    });
  }

  String _duplicateTabName(String name) {
    var candidate = '$name (copia)';
    var number = 2;
    while (_documents.contains(candidate)) {
      candidate = '$name (copia $number)';
      number++;
    }
    return candidate;
  }

  void _handleTabAction(String name, _TabAction action) {
    final index = _documents.indexOf(name);
    if (index < 0) return;
    switch (action) {
      case _TabAction.duplicate:
        setState(() {
          final copy = _duplicateTabName(name);
          _documents.insert(index + 1, copy);
          _dirtyDocuments.add(copy);
          _activeDocument = index + 1;
        });
      case _TabAction.close:
        _closeDocument(index);
      case _TabAction.closeOthers:
        setState(() {
          _documents
            ..clear()
            ..add(name);
          _activeDocument = 0;
        });
      case _TabAction.closeRight:
        setState(() {
          _documents.removeRange(index + 1, _documents.length);
          if (_activeDocument > index) _activeDocument = index;
        });
      case _TabAction.closeAll:
        setState(() {
          _documents.clear();
          _activeDocument = -1;
        });
    }
  }

  void _runTabShortcut(_TabAction action) {
    if (_activeDocument < 0 || _activeDocument >= _documents.length) return;
    if (action == _TabAction.closeOthers && _documents.length < 2) return;
    if (action == _TabAction.closeRight &&
        _activeDocument == _documents.length - 1) {
      return;
    }
    _handleTabAction(_documents[_activeDocument], action);
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: _showsTabKeyboardShortcuts
          ? {
              for (final entry in _tabShortcuts.entries)
                entry.value.activator: () => _runTabShortcut(entry.key),
            }
          : const {},
      child: Focus(
        autofocus: _showsTabKeyboardShortcuts,
        child: Scaffold(
          body: Column(
            children: [
              _DocumentTabs(
                documents: _documents,
                dirtyDocuments: _dirtyDocuments,
                activeIndex: _activeDocument,
                onSelect: (index) => setState(() => _activeDocument = index),
                onClose: _closeDocument,
                onTabAction: _handleTabAction,
                onAdd: _openDocument,
                onHome: () => setState(() => _activeDocument = -1),
                onOpenSettings: widget.onOpenSettings,
              ),
              Expanded(
                child: UiLabContentTransition(
                  child: _activeDocument < 0
                      ? HomePage(
                          key: const ValueKey('workspace-home'),
                          controller: _home,
                          onOpenProject: _openHomeProject,
                          onOpenSettings: widget.onOpenSettings,
                        )
                      : KeyedSubtree(
                          key: ValueKey(
                            'workspace-${_documents[_activeDocument]}',
                          ),
                          child: _buildEditorWorkspace(
                            _documents[_activeDocument],
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditorWorkspace(String documentName) => LayoutBuilder(
    builder: (context, constraints) {
      final layersPanel = Column(
        children: [
          _PanelHeader(
            selectionCount: _selected.length,
            onGroup: _groupSelection,
            onCreate: _create,
          ),
          const Divider(height: 1, color: Color(0xff29292d)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
              children: _buildNodes(_roots, 0),
            ),
          ),
        ],
      );
      if (constraints.maxWidth < 880) {
        return _MobileWorkspace(
          documentName: documentName,
          layersPanel: layersPanel,
        );
      }
      return _DesktopWorkspace(
        documentName: documentName,
        layersPanel: ColoredBox(
          color: const Color(0xff1b1b1e),
          child: layersPanel,
        ),
        onClearSelection: _clearSelection,
        onCreateVector: _createVector,
        onCreateText: () => _create(LayerKind.text),
        onAddMedia: _addMedia,
      );
    },
  );

  List<Widget> _buildNodes(List<LayerNode> nodes, int depth) {
    final widgets = <Widget>[];
    for (final node in nodes) {
      widgets.add(
        _LayerRow(
          key: ValueKey(node.id),
          node: node,
          depth: depth,
          expanded: _expanded.contains(node.id),
          selected: _selected.contains(node.id),
          hovered: _hovered == node.id,
          onHover: (hovering) => setState(() {
            _hovered = hovering ? node.id : null;
          }),
          onTap: () => _select(node.id),
          onLongPress: () => _beginMultiSelect(node.id),
          onExpand: () => _toggleExpanded(node.id),
          onVisibility: () => setState(() {
            node.visible = !node.visible;
            _markActiveDocumentChanged();
          }),
          onLock: () => setState(() {
            node.locked = !node.locked;
            _markActiveDocumentChanged();
          }),
          onDrop: (draggedId) => _drop(draggedId, node.id),
        ),
      );
      if (node.isGroup && _expanded.contains(node.id)) {
        widgets.addAll(_buildNodes(node.children, depth + 1));
      }
    }
    return widgets;
  }
}

class _DocumentTabs extends StatelessWidget {
  const _DocumentTabs({
    required this.documents,
    required this.dirtyDocuments,
    required this.activeIndex,
    required this.onSelect,
    required this.onClose,
    required this.onTabAction,
    required this.onAdd,
    required this.onHome,
    this.onOpenSettings,
  });

  final List<String> documents;
  final Set<String> dirtyDocuments;
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final void Function(String name, _TabAction action) onTabAction;
  final VoidCallback onAdd;
  final VoidCallback onHome;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final isHome = activeIndex < 0;
    final showWindowControls =
        _showsDesktopWindowChrome && MediaQuery.sizeOf(context).width >= 880;
    return CustomPaint(
      foregroundPainter: _TabStripBottomBorderPainter(skipHomeButton: isHome),
      child: Container(
        height: 34,
        color: const Color(0xff050506),
        child: Row(
          children: [
            Tooltip(
              message: 'Personalización',
              child: InkWell(
                onTap: onOpenSettings,
                child: Container(
                  width: 52,
                  decoration: isHome
                      ? BoxDecoration(
                          border: Border(
                            right: BorderSide(
                              color: context.uiColors.menuBorder.withValues(
                                alpha: .55,
                              ),
                            ),
                          ),
                        )
                      : null,
                  child: const Center(
                    child: Text(
                      'V',
                      style: TextStyle(
                        color: Color(0xffa8a8ae),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _ChromeButton(
              glyph: _ChromeGlyph.home,
              tooltip: 'Inicio',
              active: isHome,
              width: 44,
              onPressed: onHome,
            ),
            Expanded(
              child: Stack(
                children: [
                  if (_showsDesktopWindowChrome)
                    const Positioned.fill(child: _WindowDragRegion()),
                  Positioned.fill(
                    child: _AnimatedTabStrip(
                      documents: documents,
                      dirtyDocuments: dirtyDocuments,
                      activeIndex: activeIndex,
                      onSelect: onSelect,
                      onClose: onClose,
                      onTabAction: onTabAction,
                      onAdd: onAdd,
                    ),
                  ),
                ],
              ),
            ),
            if (showWindowControls) ...[
              const _WindowControlButton(type: _WindowControl.minimize),
              const _WindowControlButton(type: _WindowControl.maximize),
              const _WindowControlButton(type: _WindowControl.close),
            ],
          ],
        ),
      ),
    );
  }
}

class _TabStripBottomBorderPainter extends CustomPainter {
  const _TabStripBottomBorderPainter({required this.skipHomeButton});

  final bool skipHomeButton;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xff202023)
      ..strokeWidth = 1;
    final y = size.height - .5;
    if (skipHomeButton) {
      canvas.drawLine(Offset(0, y), Offset(52, y), paint);
      canvas.drawLine(Offset(96, y), Offset(size.width, y), paint);
    } else {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TabStripBottomBorderPainter oldDelegate) =>
      oldDelegate.skipHomeButton != skipHomeButton;
}

class _WindowDragRegion extends StatelessWidget {
  const _WindowDragRegion();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => _invokeWindowChrome('drag'),
      onDoubleTap: () => _invokeWindowChrome('toggleMaximize'),
      child: const MouseRegion(cursor: SystemMouseCursors.basic),
    );
  }
}

enum _WindowControl { minimize, maximize, close }

class _WindowControlButton extends StatefulWidget {
  const _WindowControlButton({required this.type});

  final _WindowControl type;

  @override
  State<_WindowControlButton> createState() => _WindowControlButtonState();
}

class _WindowControlButtonState extends State<_WindowControlButton> {
  bool _hovered = false;

  String get _tooltip => switch (widget.type) {
    _WindowControl.minimize => 'Minimizar',
    _WindowControl.maximize => 'Maximizar / restaurar',
    _WindowControl.close => 'Cerrar',
  };

  String get _method => switch (widget.type) {
    _WindowControl.minimize => 'minimize',
    _WindowControl.maximize => 'toggleMaximize',
    _WindowControl.close => 'close',
  };

  @override
  Widget build(BuildContext context) {
    final close = widget.type == _WindowControl.close;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: _tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _invokeWindowChrome(_method),
          child: AnimatedContainer(
            duration: context.uiQuickMotion,
            width: 40,
            height: 34,
            color: _hovered
                ? close
                      ? const Color(0xff64272c)
                      : const Color(0xff151517)
                : const Color(0xff050506),
            alignment: Alignment.center,
            child: CustomPaint(
              size: const Size(11, 11),
              painter: _WindowControlPainter(
                type: widget.type,
                color: _hovered && close
                    ? const Color(0xffeee6e7)
                    : _hovered
                    ? const Color(0xffb9b9bf)
                    : const Color(0xff7d7d84),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WindowControlPainter extends CustomPainter {
  const _WindowControlPainter({required this.type, required this.color});

  final _WindowControl type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = .9
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;
    switch (type) {
      case _WindowControl.minimize:
        canvas.drawLine(
          Offset(2.2, size.height / 2),
          Offset(size.width - 2.2, size.height / 2),
          paint,
        );
      case _WindowControl.maximize:
        canvas.drawRect(const Rect.fromLTWH(2, 2, 7, 7), paint);
      case _WindowControl.close:
        canvas.drawLine(const Offset(2.2, 2.2), const Offset(8.8, 8.8), paint);
        canvas.drawLine(const Offset(8.8, 2.2), const Offset(2.2, 8.8), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WindowControlPainter oldDelegate) =>
      type != oldDelegate.type || color != oldDelegate.color;
}

enum _ChromeGlyph { home, close, plus }

class _ChromeButton extends StatefulWidget {
  const _ChromeButton({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
    this.width = 50,
    this.color = const Color(0xffe8e8eb),
    this.transparent = false,
  });

  final _ChromeGlyph glyph;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;
  final double width;
  final Color color;
  final bool transparent;

  @override
  State<_ChromeButton> createState() => _ChromeButtonState();
}

class _ChromeButtonState extends State<_ChromeButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final asset = switch (widget.glyph) {
      _ChromeGlyph.home => 'assets/icons/lucide-house.svg',
      _ChromeGlyph.close => 'assets/icons/close.svg',
      _ChromeGlyph.plus => 'assets/icons/plus.svg',
    };
    final background = widget.transparent
        ? Colors.transparent
        : widget.active
        ? const Color(0xff1b1b1e)
        : _hovered
        ? const Color(0xff141416)
        : const Color(0xff050506);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.tooltip,
        child: InkWell(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: context.uiQuickMotion,
            width: widget.width,
            height: 34,
            color: background,
            alignment: Alignment.center,
            child: SvgPicture.asset(
              asset,
              width: widget.glyph == _ChromeGlyph.home ? 20 : 16,
              height: widget.glyph == _ChromeGlyph.home ? 20 : 16,
              colorFilter: ColorFilter.mode(widget.color, BlendMode.srcIn),
            ),
          ),
        ),
      ),
    );
  }
}

enum _TabAction { duplicate, close, closeOthers, closeRight, closeAll }

class _TabShortcut {
  const _TabShortcut(this.label, this.activator);

  final String label;
  final SingleActivator activator;
}

const _tabShortcuts = <_TabAction, _TabShortcut>{
  _TabAction.duplicate: _TabShortcut(
    'Ctrl+Shift+D',
    SingleActivator(LogicalKeyboardKey.keyD, control: true, shift: true),
  ),
  _TabAction.close: _TabShortcut(
    'Ctrl+W',
    SingleActivator(LogicalKeyboardKey.keyW, control: true),
  ),
  _TabAction.closeOthers: _TabShortcut(
    'Ctrl+Alt+W',
    SingleActivator(LogicalKeyboardKey.keyW, control: true, alt: true),
  ),
  _TabAction.closeRight: _TabShortcut(
    'Alt+Shift+W',
    SingleActivator(LogicalKeyboardKey.keyW, alt: true, shift: true),
  ),
  _TabAction.closeAll: _TabShortcut(
    'Ctrl+Shift+W',
    SingleActivator(LogicalKeyboardKey.keyW, control: true, shift: true),
  ),
};

class _AnimatedTabStrip extends StatefulWidget {
  const _AnimatedTabStrip({
    required this.documents,
    required this.dirtyDocuments,
    required this.activeIndex,
    required this.onSelect,
    required this.onClose,
    required this.onTabAction,
    required this.onAdd,
  });

  static const tabWidth = 136.0;
  static const addWidth = 42.0;

  final List<String> documents;
  final Set<String> dirtyDocuments;
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final void Function(String name, _TabAction action) onTabAction;
  final VoidCallback onAdd;

  @override
  State<_AnimatedTabStrip> createState() => _AnimatedTabStripState();
}

class _AnimatedTabStripState extends State<_AnimatedTabStrip> {
  final GlobalKey<AnimatedListState> _listKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  late final List<String> _items;

  @override
  void initState() {
    super.initState();
    _items = List<String>.from(widget.documents);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollTabs(int direction) {
    if (!_scrollController.hasClients ||
        !_scrollController.position.hasContentDimensions) {
      return;
    }
    final position = _scrollController.position;
    final target = (position.pixels + direction * _AnimatedTabStrip.tabWidth)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    unawaited(
      _scrollController.animateTo(
        target,
        duration: context.uiQuickMotion,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _revealActiveTab() {
    if (!_scrollController.hasClients ||
        !_scrollController.position.hasContentDimensions ||
        widget.activeIndex < 0) {
      return;
    }
    final position = _scrollController.position;
    final start = widget.activeIndex * _AnimatedTabStrip.tabWidth;
    final end = start + _AnimatedTabStrip.tabWidth;
    final target = start < position.pixels
        ? start
        : end > position.pixels + position.viewportDimension
        ? end - position.viewportDimension
        : position.pixels;
    unawaited(
      _scrollController.animateTo(
        target
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
        duration: context.uiQuickMotion,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    var changed = false;
    var added = false;
    for (var index = _items.length - 1; index >= 0; index--) {
      if (widget.documents.contains(_items[index])) continue;
      final removed = _items.removeAt(index);
      changed = true;
      _listKey.currentState?.removeItem(
        index,
        (context, animation) =>
            _transition(_tab(removed, enabled: false), animation),
        duration: context.uiMotion(UiLabMotionTiming.panel),
      );
    }
    for (var index = 0; index < widget.documents.length; index++) {
      if (index < _items.length && _items[index] == widget.documents[index]) {
        continue;
      }
      _items.insert(index, widget.documents[index]);
      changed = true;
      added = true;
      _listKey.currentState?.insertItem(
        index,
        duration: context.uiMotion(UiLabMotionTiming.panel),
      );
    }
    if (widget.activeIndex != oldWidget.activeIndex || changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _revealActiveTab();
        if (added) {
          Future<void>.delayed(context.uiMotion(UiLabMotionTiming.panel), () {
            if (mounted) _revealActiveTab();
          });
        }
      });
    }
  }

  Widget _tab(String name, {bool enabled = true}) {
    final index = widget.documents.indexOf(name);
    return _DocumentTab(
      key: ValueKey('document-tab-$name'),
      name: name,
      active: enabled && index == widget.activeIndex,
      dirty: enabled && widget.dirtyDocuments.contains(name),
      onTap: enabled && index >= 0 ? () => widget.onSelect(index) : () {},
      onClose: enabled && index >= 0 ? () => widget.onClose(index) : () {},
      onContextMenu: enabled && index >= 0
          ? (position) => _showTabMenu(name, position)
          : (_) {},
    );
  }

  Future<void> _showTabMenu(String name, Offset position) async {
    final index = widget.documents.indexOf(name);
    if (index < 0) return;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final showShortcuts =
        _showsTabKeyboardShortcuts && overlay.size.width >= 880;
    final action = await showUiLabFadeMenu<_TabAction>(
      context: context,
      anchor: position,
      constraints: BoxConstraints(
        minWidth: showShortcuts ? 322 : 250,
        maxWidth: showShortcuts ? 360 : 300,
      ),
      items: [
        PopupMenuItem(
          value: _TabAction.duplicate,
          height: 43,
          child: _TabMenuRow(
            label: 'Duplicar pestaña',
            shortcut: showShortcuts
                ? _tabShortcuts[_TabAction.duplicate]!.label
                : null,
          ),
        ),
        PopupMenuItem(
          value: _TabAction.close,
          height: 43,
          child: _TabMenuRow(
            label: 'Cerrar pestaña',
            shortcut: showShortcuts
                ? _tabShortcuts[_TabAction.close]!.label
                : null,
          ),
        ),
        const PopupMenuItem(
          enabled: false,
          height: 9,
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Divider(height: 1, color: Color(0xff3a3a3e)),
        ),
        PopupMenuItem(
          value: _TabAction.closeOthers,
          enabled: widget.documents.length > 1,
          height: 43,
          child: _TabMenuRow(
            label: 'Cerrar las demás',
            shortcut: showShortcuts
                ? _tabShortcuts[_TabAction.closeOthers]!.label
                : null,
          ),
        ),
        PopupMenuItem(
          value: _TabAction.closeRight,
          enabled: index < widget.documents.length - 1,
          height: 43,
          child: _TabMenuRow(
            label: 'Cerrar a la derecha',
            shortcut: showShortcuts
                ? _tabShortcuts[_TabAction.closeRight]!.label
                : null,
          ),
        ),
        PopupMenuItem(
          value: _TabAction.closeAll,
          height: 43,
          child: _TabMenuRow(
            label: 'Cerrar todas las pestañas',
            shortcut: showShortcuts
                ? _tabShortcuts[_TabAction.closeAll]!.label
                : null,
          ),
        ),
      ],
    );
    if (!mounted || action == null || !widget.documents.contains(name)) return;
    widget.onTabAction(name, action);
  }

  Widget _transition(Widget child, Animation<double> animation) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: UiLabMotionTiming.enter,
      reverseCurve: UiLabMotionTiming.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SizeTransition(
        sizeFactor: curved,
        axis: Axis.horizontal,
        alignment: Alignment.centerLeft,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(-.04, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      ),
    );
  }

  Widget _animatedList({ScrollPhysics? physics, EdgeInsets? padding}) {
    return AnimatedList(
      key: _listKey,
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: physics,
      padding: padding,
      initialItemCount: _items.length,
      itemBuilder: (context, index, animation) =>
          _transition(_tab(_items[index]), animation),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final overflows =
            _items.length * _AnimatedTabStrip.tabWidth +
                _AnimatedTabStrip.addWidth >
            constraints.maxWidth;
        if (!overflows) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  width: _items.length * _AnimatedTabStrip.tabWidth,
                  height: 34,
                  duration: context.uiMotion(UiLabMotionTiming.panel),
                  curve: UiLabMotionTiming.enter,
                  child: _animatedList(
                    physics: const NeverScrollableScrollPhysics(),
                  ),
                ),
                _ChromeButton(
                  glyph: _ChromeGlyph.plus,
                  tooltip: 'Nuevo documento',
                  width: _AnimatedTabStrip.addWidth,
                  color: const Color(0xff58d7d0),
                  onPressed: widget.onAdd,
                ),
              ],
            ),
          );
        }

        return Row(
          children: [
            AnimatedBuilder(
              animation: _scrollController,
              builder: (context, child) => _TabScrollArrow(
                key: const ValueKey('tab-scroll-left'),
                direction: -1,
                enabled:
                    _scrollController.hasClients &&
                    _scrollController.position.hasContentDimensions &&
                    _scrollController.position.extentBefore > 1,
                onPressed: () => _scrollTabs(-1),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _animatedList()),
                  const Positioned(
                    top: 0,
                    right: 0,
                    bottom: 0,
                    width: 18,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0x00050506), Color(0xff050506)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedBuilder(
              animation: _scrollController,
              builder: (context, child) => _TabScrollArrow(
                key: const ValueKey('tab-scroll-right'),
                direction: 1,
                enabled:
                    !_scrollController.hasClients ||
                    !_scrollController.position.hasContentDimensions ||
                    _scrollController.position.extentAfter > 1,
                onPressed: () => _scrollTabs(1),
              ),
            ),
            _ChromeButton(
              glyph: _ChromeGlyph.plus,
              tooltip: 'Nuevo documento',
              width: _AnimatedTabStrip.addWidth,
              color: const Color(0xff58d7d0),
              onPressed: widget.onAdd,
            ),
          ],
        );
      },
    );
  }
}

class _TabScrollArrow extends StatelessWidget {
  const _TabScrollArrow({
    super.key,
    required this.direction,
    required this.enabled,
    required this.onPressed,
  });

  final int direction;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = direction < 0 ? 'Pestañas anteriores' : 'Pestañas siguientes';
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: label,
          child: SizedBox(
            width: 25,
            height: 34,
            child: Icon(
              direction < 0
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              size: 17,
              color: enabled
                  ? const Color(0xffa5a5ad)
                  : const Color(0xff55555c),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabMenuRow extends StatelessWidget {
  const _TabMenuRow({required this.label, this.shortcut});

  final String label;
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 5, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: const TextStyle(
                color: Color(0xffeeeeef),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (shortcut != null) ...[
            const SizedBox(width: 14),
            Text(
              shortcut!,
              style: const TextStyle(
                color: Color(0xff898990),
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DocumentTab extends StatefulWidget {
  const _DocumentTab({
    super.key,
    required this.name,
    required this.active,
    required this.dirty,
    required this.onTap,
    required this.onClose,
    required this.onContextMenu,
  });

  final String name;
  final bool active;
  final bool dirty;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final ValueChanged<Offset> onContextMenu;

  @override
  State<_DocumentTab> createState() => _DocumentTabState();
}

class _DocumentTabState extends State<_DocumentTab> {
  bool _hovered = false;
  bool _closeHovered = false;

  @override
  Widget build(BuildContext context) {
    final showClose = _closeHovered || (widget.active && !widget.dirty);
    final background = widget.active
        ? const Color(0xff1b1b1e)
        : _hovered
        ? const Color(0xff111113)
        : const Color(0xff050506);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onSecondaryTapDown: (details) =>
            widget.onContextMenu(details.globalPosition),
        onLongPressStart: (details) =>
            widget.onContextMenu(details.globalPosition),
        child: AnimatedContainer(
          duration: context.uiQuickMotion,
          width: _AnimatedTabStrip.tabWidth,
          height: 34,
          padding: const EdgeInsets.only(left: 15, right: 7),
          decoration: BoxDecoration(color: background),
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
                    color: widget.active
                        ? const Color(0xfff4f4f6)
                        : const Color(0xffa7a7ad),
                  ),
                ),
              ),
              SizedBox(
                width: 28,
                height: 34,
                child: MouseRegion(
                  key: ValueKey('document-close-slot-${widget.name}'),
                  onEnter: (_) => setState(() => _closeHovered = true),
                  onExit: (_) => setState(() => _closeHovered = false),
                  child: AnimatedSwitcher(
                    duration: context.uiQuickMotion,
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: showClose
                        ? _ChromeButton(
                            key: const ValueKey('document-close-control'),
                            glyph: _ChromeGlyph.close,
                            tooltip: 'Cerrar ${widget.name}',
                            width: 28,
                            color: const Color(0xffb9b9bf),
                            transparent: true,
                            onPressed: widget.onClose,
                          )
                        : widget.dirty
                        ? Tooltip(
                            key: ValueKey('document-unsaved-${widget.name}'),
                            message: 'Cambios sin guardar',
                            child: const SizedBox(
                              width: 28,
                              height: 34,
                              child: Center(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Color(0xffa8a8af),
                                    shape: BoxShape.circle,
                                  ),
                                  child: SizedBox(width: 6, height: 6),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox(
                            key: ValueKey('document-clean-control'),
                            width: 28,
                            height: 34,
                          ),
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

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({
    required this.selectionCount,
    required this.onGroup,
    required this.onCreate,
  });

  final int selectionCount;
  final VoidCallback onGroup;
  final ValueChanged<LayerKind> onCreate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Scene',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            AnimatedSwitcher(
              duration: context.uiQuickMotion,
              child: selectionCount > 1
                  ? _HeaderButton(
                      key: const ValueKey('group'),
                      icon: Icons.create_new_folder_outlined,
                      tooltip: 'Agrupar selección',
                      onPressed: onGroup,
                    )
                  : const SizedBox(key: ValueKey('empty'), width: 0),
            ),
            _HeaderButton(
              icon: Icons.format_list_bulleted_rounded,
              tooltip: 'Opciones de capas',
              onPressed: () {},
            ),
            UiLabFadeMenuButton<LayerKind>(
              tooltip: 'Crear capa',
              position: PopupMenuPosition.under,
              offset: const Offset(0, 5),
              constraints: const BoxConstraints(minWidth: 205, maxWidth: 245),
              onSelected: onCreate,
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: LayerKind.rectangle,
                  height: 43,
                  child: _CreateMenuItem.shape('Rectángulo'),
                ),
                PopupMenuItem(
                  value: LayerKind.text,
                  height: 43,
                  child: _CreateMenuItem(Icons.title_rounded, 'Texto'),
                ),
              ],
              child: const SizedBox(
                width: 34,
                height: 34,
                child: Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: Color(0xffd8d8dd),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateMenuItem extends StatelessWidget {
  const _CreateMenuItem(this.icon, this.label) : shape = null;
  const _CreateMenuItem.shape(this.label) : icon = null, shape = label;

  final IconData? icon;
  final String label;
  final String? shape;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        children: [
          if (shape case final selectedShape?)
            _ShapeGlyph(shape: selectedShape, size: 20)
          else
            Icon(icon, size: 20, color: context.uiColors.textSecondary),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: context.uiColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShapeGlyph extends StatelessWidget {
  const _ShapeGlyph({required this.shape, required this.size});

  final String shape;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ShapeGlyphPainter(shape, context.uiColors.textSecondary),
  );
}

class _ShapeGlyphPainter extends CustomPainter {
  const _ShapeGlyphPainter(this.shape, this.color);

  final String shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 20, size.height / 20);
    final paint = Paint()..color = color;
    switch (shape) {
      case 'Rectángulo':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(2, 2, 16, 16),
            const Radius.circular(5),
          ),
          paint,
        );
      case 'Elipse':
        canvas.drawCircle(const Offset(10, 10), 8, paint);
      case 'Triángulo':
        final triangle = Path()
          ..moveTo(8.4, 3.1)
          ..quadraticBezierTo(10, 0.6, 11.6, 3.1)
          ..lineTo(18, 15)
          ..quadraticBezierTo(19.6, 18, 16, 18)
          ..lineTo(4, 18)
          ..quadraticBezierTo(0.4, 18, 2, 15)
          ..close();
        canvas.drawPath(triangle, paint);
      case 'Estrella':
        final star = Path()
          ..moveTo(10, 1.5)
          ..lineTo(12.5, 6.7)
          ..lineTo(18.3, 7.4)
          ..lineTo(14.1, 11.5)
          ..lineTo(15.2, 17.5)
          ..lineTo(10, 14.7)
          ..lineTo(4.8, 17.5)
          ..lineTo(5.9, 11.5)
          ..lineTo(1.7, 7.4)
          ..lineTo(7.5, 6.7)
          ..close();
        canvas.drawPath(star, paint);
        canvas.drawPath(
          star,
          Paint()
            ..color = paint.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeJoin = StrokeJoin.round,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShapeGlyphPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: const Color(0xffb9b9c0)),
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    super.key,
    required this.node,
    required this.depth,
    required this.expanded,
    required this.selected,
    required this.hovered,
    required this.onHover,
    required this.onTap,
    required this.onLongPress,
    required this.onExpand,
    required this.onVisibility,
    required this.onLock,
    required this.onDrop,
  });

  final LayerNode node;
  final int depth;
  final bool expanded;
  final bool selected;
  final bool hovered;
  final ValueChanged<bool> onHover;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onExpand;
  final VoidCallback onVisibility;
  final VoidCallback onLock;
  final ValueChanged<String> onDrop;

  IconData get _kindIcon => switch (node.kind) {
    LayerKind.rectangle => Icons.crop_square_rounded,
    LayerKind.text => Icons.title_rounded,
    LayerKind.vector => Icons.interests_outlined,
    LayerKind.group => Icons.folder_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final showActions = hovered || selected || node.locked || !node.visible;
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != node.id,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidates, rejected) {
        final isDropTarget = candidates.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: LongPressDraggable<String>(
            data: node.id,
            delay: const Duration(milliseconds: 260),
            onDragStarted: onLongPress,
            feedback: Material(
              color: Colors.transparent,
              child: Container(
                width: 250,
                height: 43,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: const Color(0xee343438),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  node.name,
                  style: const TextStyle(fontFamily: 'Inter'),
                ),
              ),
            ),
            child: MouseRegion(
              onEnter: (_) => onHover(true),
              onExit: (_) => onHover(false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                onLongPress: onLongPress,
                child: AnimatedContainer(
                  duration: context.uiQuickMotion,
                  curve: Curves.easeOut,
                  height: 43,
                  padding: EdgeInsets.only(left: 5 + depth * 21.0, right: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? context.uiColors.accent
                        : isDropTarget
                        ? context.uiColors.accentTint
                        : hovered
                        ? context.uiColors.hover
                        : Colors.transparent,
                    border: isDropTarget
                        ? Border.all(
                            color: context.uiColors.accentSoft,
                            width: 1,
                          )
                        : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 25,
                        child: node.isGroup
                            ? IconButton(
                                padding: EdgeInsets.zero,
                                splashRadius: 14,
                                onPressed: onExpand,
                                icon: AnimatedRotation(
                                  turns: expanded ? .25 : 0,
                                  duration: context.uiQuickMotion,
                                  child: const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      Icon(
                        _kindIcon,
                        size: 18,
                        color: selected
                            ? context.uiColors.onAccent
                            : const Color(0xffb9b9c0),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected
                                ? context.uiColors.onAccent
                                : node.visible
                                ? const Color(0xfff3f3f5)
                                : const Color(0xff83838a),
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: showActions ? 1 : 0,
                        duration: context.uiQuickMotion,
                        child: IgnorePointer(
                          ignoring: !showActions,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _RowAction(
                                icon: node.locked
                                    ? Icons.lock_rounded
                                    : Icons.lock_open_rounded,
                                tooltip: node.locked
                                    ? 'Desbloquear'
                                    : 'Bloquear',
                                onPressed: onLock,
                              ),
                              _RowAction(
                                icon: node.visible
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                tooltip: node.visible ? 'Ocultar' : 'Mostrar',
                                onPressed: onVisibility,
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
        );
      },
    );
  }
}

class _RowAction extends StatelessWidget {
  const _RowAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 32,
      child: IconButton(
        padding: EdgeInsets.zero,
        splashRadius: 14,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 16, color: const Color(0xfff1f1f4)),
      ),
    );
  }
}

enum _MobileTool { layers, move, size, style, vector }

class _MobileWorkspace extends StatefulWidget {
  const _MobileWorkspace({
    required this.documentName,
    required this.layersPanel,
  });

  final String documentName;
  final Widget layersPanel;

  @override
  State<_MobileWorkspace> createState() => _MobileWorkspaceState();
}

class _MobileWorkspaceState extends State<_MobileWorkspace> {
  _MobileTool? _activeTool = _MobileTool.move;
  bool _layersOpen = false;
  int _mobileMoveMode = 0;
  double _x = 128;
  double _y = 64;
  double _sensitivity = 1;
  String _mobileReference = 'Lienzo';

  void _selectTool(_MobileTool tool) {
    setState(() {
      if (tool == _MobileTool.layers) {
        _layersOpen = !_layersOpen;
        _activeTool = null;
      } else {
        _layersOpen = false;
        _activeTool = _activeTool == tool ? null : tool;
      }
    });
  }

  void _move(double dx, double dy) {
    setState(() {
      _x += dx;
      _y += dy;
    });
  }

  void _align(int action) {
    setState(() {
      switch (action) {
        case 0:
          _x = 0;
        case 1:
          _x = 340;
        case 2:
          _x = 680;
        case 3:
          _y = 0;
        case 4:
          _y = 260;
        case 5:
          _y = 520;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final drawerWidth = (constraints.maxWidth * .70).clamp(
                230.0,
                310.0,
              );
              final panelHeight = (constraints.maxHeight * .31).clamp(
                160.0,
                250.0,
              );
              return Stack(
                children: [
                  Positioned.fill(
                    child: _CanvasBackdrop(documentName: widget.documentName),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: panelHeight,
                    child: IgnorePointer(
                      ignoring: _activeTool == null,
                      child: AnimatedSwitcher(
                        duration: context.uiMotion(UiLabMotionTiming.panel),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, .035),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                              fit: StackFit.expand,
                              children: [...previousChildren, ?currentChild],
                            ),
                        child: _activeTool == null
                            ? const SizedBox(
                                key: ValueKey('mobile-tool-hidden'),
                              )
                            : _buildToolPanel(_activeTool!),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    ignoring: !_layersOpen,
                    child: AnimatedOpacity(
                      duration: context.uiQuickMotion,
                      opacity: _layersOpen ? 1 : 0,
                      child: GestureDetector(
                        onTap: () => setState(() => _layersOpen = false),
                        child: Container(color: const Color(0x59000000)),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: context.uiMotion(UiLabMotionTiming.panel),
                    curve: Curves.easeOutCubic,
                    left: _layersOpen ? 0 : -drawerWidth - 16,
                    top: 0,
                    bottom: 0,
                    width: drawerWidth,
                    child: Material(
                      color: const Color(0xff1b1b1e),
                      elevation: 14,
                      shadowColor: Colors.black54,
                      child: widget.layersPanel,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        _MobileToolDock(
          activeTool: _layersOpen ? _MobileTool.layers : _activeTool,
          onSelected: _selectTool,
        ),
      ],
    );
  }

  Widget _buildToolPanel(_MobileTool tool) {
    return switch (tool) {
      _MobileTool.move => MobileMovePanel(
        key: const ValueKey('mobile-move'),
        x: _x,
        y: _y,
        mode: _mobileMoveMode,
        sensitivity: _sensitivity,
        reference: _mobileReference,
        onPositionChanged: (x, y) => setState(() {
          _x = x;
          _y = y;
        }),
        onModeChanged: (value) => setState(() => _mobileMoveMode = value),
        onReferenceChanged: (value) {
          setState(() => _mobileReference = value);
        },
        onSensitivityChanged: (value) {
          setState(() => _sensitivity = value);
        },
        onMove: _move,
        onAlign: _align,
      ),
      _MobileTool.size => const _MobilePlaceholderPanel(
        key: ValueKey('mobile-size'),
        title: 'Tamaño y rotación',
        subtitle: 'La siguiente sección contextual del UI Lab.',
      ),
      _MobileTool.style => const MobileColorPanel(
        key: ValueKey('mobile-style'),
      ),
      _MobileTool.vector => const _MobilePlaceholderPanel(
        key: ValueKey('mobile-vector'),
        title: 'Vector',
        subtitle: 'Herramientas contextuales del objeto seleccionado.',
      ),
      _MobileTool.layers => const SizedBox.shrink(),
    };
  }
}

class _MobilePlaceholderPanel extends StatelessWidget {
  const _MobilePlaceholderPanel({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: Color(0xff1b1b1e),
        border: Border(top: BorderSide(color: Color(0xff343439))),
      ),
      child: Row(
        children: [
          const _ShapeMark(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xff898990),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileToolDock extends StatelessWidget {
  const _MobileToolDock({required this.activeTool, required this.onSelected});

  final _MobileTool? activeTool;
  final ValueChanged<_MobileTool> onSelected;

  static const tools = [
    (_MobileTool.layers, 'Capas', 'tool-layers'),
    (_MobileTool.move, 'Mover', 'tool-move'),
    (_MobileTool.size, 'Tamaño', 'tool-size'),
    (_MobileTool.style, 'Estilo', 'tool-style'),
    (_MobileTool.vector, 'Vector', 'tool-vector'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 58,
        decoration: const BoxDecoration(
          color: Color(0xff111113),
          border: Border(top: BorderSide(color: Color(0xff303034))),
        ),
        child: Row(
          children: [
            for (final tool in tools)
              Expanded(
                child: _MobileToolButton(
                  label: tool.$2,
                  asset: tool.$3,
                  selected: activeTool == tool.$1,
                  onTap: () => onSelected(tool.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MobileToolButton extends StatelessWidget {
  const _MobileToolButton({
    required this.label,
    required this.asset,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String asset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? context.uiColors.accentSoft
        : const Color(0xff85858c);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/icons/$asset.svg',
              width: 19,
              height: 19,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LayersResizeHandle extends StatefulWidget {
  const _LayersResizeHandle({
    required this.width,
    required this.panelWidth,
    required this.onResize,
    required this.onReset,
  });

  final double width;
  final double panelWidth;
  final ValueChanged<double> onResize;
  final VoidCallback onReset;

  @override
  State<_LayersResizeHandle> createState() => _LayersResizeHandleState();
}

class _LayersResizeHandleState extends State<_LayersResizeHandle> {
  double? _dragStartX;
  double? _dragStartWidth;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          widget.onResize(widget.panelWidth - 8);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          widget.onResize(widget.panelWidth + 8);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (handleContext) => Semantics(
          label: 'Anchura del panel de capas',
          value: '${widget.panelWidth.round()} píxeles',
          increasedValue: '${(widget.panelWidth + 8).round()} píxeles',
          decreasedValue: '${(widget.panelWidth - 8).round()} píxeles',
          onIncrease: () => widget.onResize(widget.panelWidth + 8),
          onDecrease: () => widget.onResize(widget.panelWidth - 8),
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeLeftRight,
            child: GestureDetector(
              key: const ValueKey('desktop-layers-resize-handle'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Focus.of(handleContext).requestFocus(),
              onDoubleTap: widget.onReset,
              onHorizontalDragDown: (details) {
                _dragStartX = details.globalPosition.dx;
                _dragStartWidth = widget.panelWidth;
              },
              onHorizontalDragStart: (_) =>
                  Focus.of(handleContext).requestFocus(),
              onHorizontalDragUpdate: (details) {
                final startX = _dragStartX ?? details.globalPosition.dx;
                final startWidth = _dragStartWidth ?? widget.panelWidth;
                widget.onResize(
                  startWidth + details.globalPosition.dx - startX,
                );
              },
              onHorizontalDragEnd: (_) {
                _dragStartX = null;
                _dragStartWidth = null;
              },
              child: SizedBox(
                width: widget.width,
                height: double.infinity,
                child: Center(
                  child: Container(
                    width: 1,
                    height: double.infinity,
                    color: const Color(0xff303034),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopWorkspace extends StatefulWidget {
  const _DesktopWorkspace({
    required this.documentName,
    required this.layersPanel,
    required this.onClearSelection,
    required this.onCreateVector,
    required this.onCreateText,
    required this.onAddMedia,
  });

  final String documentName;
  final Widget layersPanel;
  final VoidCallback onClearSelection;
  final ValueChanged<String> onCreateVector;
  final VoidCallback onCreateText;
  final VoidCallback onAddMedia;

  @override
  State<_DesktopWorkspace> createState() => _DesktopWorkspaceState();
}

class _DesktopWorkspaceState extends State<_DesktopWorkspace> {
  static const _defaultLayersWidth = 288.0;
  static const _minLayersWidth = 248.0;
  static const _maxLayersWidth = 360.0;
  static const _resizeHandleWidth = 8.0;

  _MobileTool? _activeTool = _MobileTool.move;
  _MobileTool _lastTool = _MobileTool.move;
  bool _layersVisible = true;
  double _layersWidth = _defaultLayersWidth;
  int _zoom = 100;

  void _selectTool(_MobileTool tool) {
    setState(() {
      if (_activeTool == tool) {
        _activeTool = null;
      } else {
        _activeTool = tool;
        _lastTool = tool;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxLayersWidth =
            (constraints.maxWidth - (_activeTool == null ? 0 : 319) - 240)
                .clamp(_minLayersWidth, _maxLayersWidth)
                .toDouble();
        final layersWidth = _layersWidth.clamp(_minLayersWidth, maxLayersWidth);
        return Row(
          children: [
            TweenAnimationBuilder<double>(
              duration: context.uiMotion(UiLabMotionTiming.panel),
              curve: Curves.easeOutCubic,
              tween: Tween(end: _layersVisible ? 1 : 0),
              child: SizedBox(
                width: layersWidth,
                child: Row(
                  children: [
                    SizedBox(
                      width: layersWidth - _resizeHandleWidth,
                      child: widget.layersPanel,
                    ),
                    _LayersResizeHandle(
                      width: _resizeHandleWidth,
                      panelWidth: layersWidth,
                      onResize: (width) => setState(() {
                        _layersWidth = width
                            .clamp(_minLayersWidth, maxLayersWidth)
                            .toDouble();
                      }),
                      onReset: () =>
                          setState(() => _layersWidth = _defaultLayersWidth),
                    ),
                  ],
                ),
              ),
              builder: (context, progress, child) => ClipRect(
                child: SizedBox(
                  key: const ValueKey('desktop-layers-viewport'),
                  width: layersWidth * progress,
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: layersWidth,
                    maxWidth: layersWidth,
                    child: Transform.translate(
                      offset: Offset(-24 * (1 - progress), 0),
                      child: Opacity(opacity: progress, child: child),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _CanvasBackdrop(documentName: widget.documentName),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _CanvasOverlayButton(
                      key: const ValueKey('desktop-layers-toggle'),
                      asset: 'tool-layers',
                      tooltip: _layersVisible
                          ? 'Ocultar capas'
                          : 'Mostrar capas',
                      selected: _layersVisible,
                      onTap: () =>
                          setState(() => _layersVisible = !_layersVisible),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _CanvasZoomControl(
                        value: _zoom,
                        onChanged: (value) => setState(() => _zoom = value),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 10,
                    bottom: 0,
                    child: Center(
                      child: _DesktopToolRail(
                        activeTool: _activeTool,
                        onSelected: _selectTool,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 14,
                    child: Center(
                      child: _CanvasCreationDock(
                        onCursor: widget.onClearSelection,
                        onCreateVector: widget.onCreateVector,
                        onCreateText: widget.onCreateText,
                        onAddMedia: widget.onAddMedia,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TweenAnimationBuilder<double>(
              duration: context.uiMotion(UiLabMotionTiming.panel),
              curve: Curves.easeOutCubic,
              tween: Tween(end: _activeTool == null ? 0 : 1),
              child: SizedBox(
                width: 319,
                child: Row(
                  children: [
                    const VerticalDivider(width: 1, color: Color(0xff303034)),
                    SizedBox(
                      width: 318,
                      child: UiLabContentTransition(
                        child: KeyedSubtree(
                          key: ValueKey('inspector-${_lastTool.name}'),
                          child: _InspectorPanel(tool: _lastTool),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              builder: (context, progress, child) => ClipRect(
                child: SizedBox(
                  key: const ValueKey('desktop-inspector-viewport'),
                  width: 319 * progress,
                  child: OverflowBox(
                    alignment: Alignment.centerRight,
                    minWidth: 319,
                    maxWidth: 319,
                    child: Transform.translate(
                      offset: Offset(24 * (1 - progress), 0),
                      child: Opacity(opacity: progress, child: child),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CanvasOverlayButton extends StatefulWidget {
  const _CanvasOverlayButton({
    super.key,
    required this.asset,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final String asset;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_CanvasOverlayButton> createState() => _CanvasOverlayButtonState();
}

class _CanvasOverlayButtonState extends State<_CanvasOverlayButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected
        ? context.uiColors.accentSoft
        : _hovered
        ? const Color(0xffb7b7be)
        : const Color(0xff85858d);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: context.uiQuickMotion,
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: widget.selected
                  ? const Color(0xf02d2934)
                  : _hovered
                  ? const Color(0xf028282c)
                  : const Color(0xe8202023),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xff39393e)),
              boxShadow: const [
                BoxShadow(color: Color(0x65000000), blurRadius: 10),
              ],
            ),
            alignment: Alignment.center,
            child: SvgPicture.asset(
              'assets/icons/${widget.asset}.svg',
              width: 17,
              height: 17,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
          ),
        ),
      ),
    );
  }
}

class _CanvasZoomControl extends StatelessWidget {
  const _CanvasZoomControl({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('desktop-zoom-control'),
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xe8202023),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xff39393e)),
        boxShadow: const [BoxShadow(color: Color(0x65000000), blurRadius: 10)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ZoomButton(
            tooltip: 'Alejar',
            icon: Icons.remove_rounded,
            onTap: () => onChanged((value - 10).clamp(10, 400)),
          ),
          GestureDetector(
            onTap: () => onChanged(100),
            child: SizedBox(
              width: 50,
              child: Center(
                child: Text(
                  '$value%',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xffb5b5bc),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          _ZoomButton(
            tooltip: 'Acercar',
            icon: Icons.add_rounded,
            onTap: () => onChanged((value + 10).clamp(10, 400)),
          ),
        ],
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 15, color: const Color(0xff898991)),
        ),
      ),
    );
  }
}

class _CanvasCreationDock extends StatelessWidget {
  const _CanvasCreationDock({
    required this.onCursor,
    required this.onCreateVector,
    required this.onCreateText,
    required this.onAddMedia,
  });

  final VoidCallback onCursor;
  final ValueChanged<String> onCreateVector;
  final VoidCallback onCreateText;
  final VoidCallback onAddMedia;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('desktop-creation-dock'),
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xe8202023),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xff39393e)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x70000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CanvasActionButton(
            tooltip: 'Deseleccionar',
            icon: Icons.near_me_outlined,
            onTap: onCursor,
          ),
          _VectorCreateButton(onCreate: onCreateVector),
          _CanvasActionButton(
            tooltip: 'Crear texto',
            icon: Icons.title_rounded,
            onTap: onCreateText,
          ),
          _CanvasActionButton(
            tooltip: 'Añadir medios',
            icon: Icons.image_outlined,
            onTap: onAddMedia,
          ),
        ],
      ),
    );
  }
}

class _CanvasActionButton extends StatelessWidget {
  const _CanvasActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 34,
          child: Icon(icon, size: 18, color: const Color(0xff9b9ba3)),
        ),
      ),
    );
  }
}

class _VectorCreateButton extends StatefulWidget {
  const _VectorCreateButton({required this.onCreate});

  final ValueChanged<String> onCreate;

  @override
  State<_VectorCreateButton> createState() => _VectorCreateButtonState();
}

class _VectorCreateButtonState extends State<_VectorCreateButton> {
  String _lastShape = 'Rectángulo';
  bool _menuOpen = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: 'Crear $_lastShape',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => widget.onCreate(_lastShape),
              child: SizedBox(
                width: 34,
                child: Center(child: _ShapeGlyph(shape: _lastShape, size: 19)),
              ),
            ),
          ),
          UiLabFadeMenuButton<String>(
            tooltip: 'Elegir forma base',
            onOpened: () => setState(() => _menuOpen = true),
            onCanceled: () => setState(() => _menuOpen = false),
            offset: const Offset(0, -210),
            constraints: const BoxConstraints(minWidth: 205, maxWidth: 245),
            onSelected: (shape) {
              setState(() {
                _lastShape = shape;
                _menuOpen = false;
              });
              widget.onCreate(shape);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'Rectángulo',
                height: 43,
                child: _CreateMenuItem.shape('Rectángulo'),
              ),
              PopupMenuItem(
                value: 'Elipse',
                height: 43,
                child: _CreateMenuItem.shape('Elipse'),
              ),
              PopupMenuItem(
                value: 'Triángulo',
                height: 43,
                child: _CreateMenuItem.shape('Triángulo'),
              ),
              PopupMenuItem(
                value: 'Estrella',
                height: 43,
                child: _CreateMenuItem.shape('Estrella'),
              ),
            ],
            child: AnimatedContainer(
              key: const ValueKey('vector-shape-menu-toggle'),
              duration: context.uiQuickMotion,
              curve: Curves.easeOutCubic,
              width: 23,
              height: 30,
              decoration: BoxDecoration(
                color: _menuOpen
                    ? context.uiColors.accentTint
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: AnimatedRotation(
                turns: _menuOpen ? 0.5 : 0,
                duration: context.uiQuickMotion,
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: _menuOpen
                      ? context.uiColors.accentSoft
                      : const Color(0xff8c8c96),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopToolRail extends StatelessWidget {
  const _DesktopToolRail({required this.activeTool, required this.onSelected});

  final _MobileTool? activeTool;
  final ValueChanged<_MobileTool> onSelected;

  static const _tools = [
    (_MobileTool.move, 'Posición', 'tool-move'),
    (_MobileTool.size, 'Tamaño', 'tool-size'),
    (_MobileTool.style, 'Estilo', 'tool-style'),
    (_MobileTool.vector, 'Vector', 'tool-vector'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('desktop-tool-rail'),
      width: 42,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xee202023),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xff38383d)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x70000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final tool in _tools)
            _DesktopToolButton(
              key: ValueKey('desktop-tool-${tool.$1.name}'),
              label: tool.$2,
              asset: tool.$3,
              selected: activeTool == tool.$1,
              onTap: () => onSelected(tool.$1),
            ),
        ],
      ),
    );
  }
}

class _DesktopToolButton extends StatefulWidget {
  const _DesktopToolButton({
    super.key,
    required this.label,
    required this.asset,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String asset;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DesktopToolButton> createState() => _DesktopToolButtonState();
}

class _DesktopToolButtonState extends State<_DesktopToolButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected
        ? context.uiColors.accentSoft
        : _hovered
        ? const Color(0xffb3b3ba)
        : const Color(0xff77777f);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.label,
        preferBelow: false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: context.uiQuickMotion,
            width: 34,
            height: 34,
            margin: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: widget.selected
                  ? const Color(0xff37313f)
                  : _hovered
                  ? const Color(0xff2b2b2f)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: SvgPicture.asset(
              'assets/icons/${widget.asset}.svg',
              width: 17,
              height: 17,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
          ),
        ),
      ),
    );
  }
}

class _InspectorPanel extends StatefulWidget {
  const _InspectorPanel({required this.tool});

  final _MobileTool tool;

  @override
  State<_InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<_InspectorPanel> {
  late final TextEditingController _xController;
  late final TextEditingController _yController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _rotationController;

  double _x = 128;
  double _y = 64;
  double _width = 320;
  double _height = 180;
  double _rotation = 0;
  bool _lockedRatio = true;
  bool _padMode = true;
  double _padSensitivity = 1;
  String _reference = 'Lienzo';

  @override
  void initState() {
    super.initState();
    _xController = TextEditingController(text: _format(_x));
    _yController = TextEditingController(text: _format(_y));
    _widthController = TextEditingController(text: _format(_width));
    _heightController = TextEditingController(text: _format(_height));
    _rotationController = TextEditingController(text: _format(_rotation));
  }

  @override
  void dispose() {
    _xController.dispose();
    _yController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  String _format(double value) {
    final rounded = value.roundToDouble();
    return value == rounded
        ? rounded.toInt().toString()
        : value.toStringAsFixed(1);
  }

  void _setPosition(double x, double y) {
    setState(() {
      _x = x;
      _y = y;
      _xController.text = _format(_x);
      _yController.text = _format(_y);
    });
  }

  void _nudge(double dx, double dy) => _setPosition(_x + dx, _y + dy);

  void _align(int action) {
    const canvasWidth = 1000.0;
    const canvasHeight = 700.0;
    switch (action) {
      case 0:
        _setPosition(0, _y);
      case 1:
        _setPosition((canvasWidth - _width) / 2, _y);
      case 2:
        _setPosition(canvasWidth - _width, _y);
      case 3:
        _setPosition(_x, 0);
      case 4:
        _setPosition(_x, (canvasHeight - _height) / 2);
      case 5:
        _setPosition(_x, canvasHeight - _height);
      case 6 || 7:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(milliseconds: 900),
            content: Text(
              'Distribuir estará disponible con selección múltiple.',
            ),
          ),
        );
    }
  }

  void _changeWidth(String raw) {
    final value = double.tryParse(raw.replaceAll(',', '.'));
    if (value == null || value <= 0) return;
    final ratio = _height / _width;
    setState(() {
      _width = value;
      if (_lockedRatio) {
        _height = value * ratio;
        _heightController.text = _format(_height);
      }
    });
  }

  void _changeHeight(String raw) {
    final value = double.tryParse(raw.replaceAll(',', '.'));
    if (value == null || value <= 0) return;
    final ratio = _width / _height;
    setState(() {
      _height = value;
      if (_lockedRatio) {
        _width = value * ratio;
        _widthController.text = _format(_width);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xff18181b),
      child: Column(
        children: [
          const SizedBox(
            height: 58,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _ShapeMark(),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Rectangle',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text('•••', style: TextStyle(color: Color(0xff88888f))),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0xff29292d)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 17, 16, 22),
              children: [
                if (widget.tool == _MobileTool.move) ...[
                  const _InspectorTitle('Posición'),
                  const SizedBox(height: 12),
                  _ReferenceSelector(
                    value: _reference,
                    onChanged: (value) => setState(() => _reference = value),
                  ),
                  const SizedBox(height: 11),
                  _AlignmentGrid(onPressed: _align),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Movimiento',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xffa2a2a9),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      _ModeToggle(
                        padMode: _padMode,
                        onChanged: (value) => setState(() => _padMode = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: context.uiQuickMotion,
                    child: _padMode
                        ? _PrecisionPad(
                            key: const ValueKey('pad'),
                            sensitivity: _padSensitivity,
                            onSensitivityChanged: (value) {
                              setState(() => _padSensitivity = value);
                            },
                            onMove: _nudge,
                          )
                        : _ArrowNudge(
                            key: const ValueKey('arrows'),
                            onMove: _nudge,
                          ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      Expanded(
                        child: _InspectorValueField(
                          controller: _xController,
                          label: 'X',
                          onSubmitted: (raw) {
                            final value = double.tryParse(
                              raw.replaceAll(',', '.'),
                            );
                            if (value != null) _setPosition(value, _y);
                          },
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _InspectorValueField(
                          controller: _yController,
                          label: 'Y',
                          onSubmitted: (raw) {
                            final value = double.tryParse(
                              raw.replaceAll(',', '.'),
                            );
                            if (value != null) _setPosition(_x, value);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                if (widget.tool == _MobileTool.size) ...[
                  Row(
                    children: [
                      const Expanded(child: _InspectorTitle('Tamaño')),
                      _RatioLock(
                        locked: _lockedRatio,
                        onTap: () =>
                            setState(() => _lockedRatio = !_lockedRatio),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _InspectorValueField(
                          controller: _widthController,
                          label: 'W',
                          onSubmitted: _changeWidth,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _InspectorValueField(
                          controller: _heightController,
                          label: 'H',
                          onSubmitted: _changeHeight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  _InspectorValueField(
                    controller: _rotationController,
                    label: '°',
                    leadingLabel: 'Rotación',
                    onSubmitted: (raw) {
                      final value = double.tryParse(raw.replaceAll(',', '.'));
                      if (value != null) setState(() => _rotation = value);
                    },
                  ),
                ],
                if (widget.tool == _MobileTool.style)
                  const SizedBox(height: 420, child: MobileColorPanel()),
                if (widget.tool == _MobileTool.vector)
                  const _DesktopInspectorEmpty(
                    icon: Icons.category_outlined,
                    title: 'Vector',
                    description: 'Los controles específicos del trazado aparecerán aquí.',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopInspectorEmpty extends StatelessWidget {
  const _DesktopInspectorEmpty({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 42),
      child: Column(
        children: [
          Icon(icon, size: 25, color: const Color(0xff77777f)),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xffc7c7cc),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              height: 1.45,
              fontSize: 10.5,
              color: Color(0xff77777f),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShapeMark extends StatelessWidget {
  const _ShapeMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xffa9a9b0), width: 1.5),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

class _InspectorTitle extends StatelessWidget {
  const _InspectorTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
  }
}

class _ReferenceSelector extends StatelessWidget {
  const _ReferenceSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xff242427),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Text(
            'Respecto a',
            style: TextStyle(fontSize: 12, color: Color(0xff8f8f96)),
          ),
          const Spacer(),
          UiLabFadeMenuButton<String>(
            tooltip: 'Cambiar referencia',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 5),
            constraints: const BoxConstraints(minWidth: 205, maxWidth: 245),
            onSelected: onChanged,
            itemBuilder: (context) => [
              for (final item in const ['Lienzo', 'Padre', 'Selección'])
                PopupMenuItem(
                  value: item,
                  height: 43,
                  child: _ReferencePopupRow(
                    value: item,
                    selected: value == item,
                  ),
                ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _referenceIcon(value),
                  size: 15,
                  color: const Color(0xffaaaab2),
                ),
                const SizedBox(width: 7),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xffededf0),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 5),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: Color(0xff88888f),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _referenceIcon(String value) => switch (value) {
  'Selección' => Icons.select_all_rounded,
  'Padre' => Icons.account_tree_outlined,
  _ => Icons.crop_free_rounded,
};

class _ReferencePopupRow extends StatelessWidget {
  const _ReferencePopupRow({required this.value, required this.selected});

  final String value;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        children: [
          Icon(_referenceIcon(value), size: 18, color: const Color(0xffeeeeef)),
          const SizedBox(width: 12),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xffeeeeef),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          if (selected)
            Icon(
              Icons.check_rounded,
              size: 16,
              color: context.uiColors.accentSoft,
            ),
        ],
      ),
    );
  }
}

class _AlignmentGrid extends StatelessWidget {
  const _AlignmentGrid({required this.onPressed});

  final ValueChanged<int> onPressed;

  static const icons = [
    'align-left',
    'align-center-horizontal',
    'align-right',
    'align-top',
    'align-center-vertical',
    'align-bottom',
    'distribute-horizontal',
    'distribute-vertical',
  ];

  static const labels = [
    'Alinear a la izquierda',
    'Centrar horizontalmente',
    'Alinear a la derecha',
    'Alinear arriba',
    'Centrar verticalmente',
    'Alinear abajo',
    'Distribuir horizontalmente',
    'Distribuir verticalmente',
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < icons.length; index++) ...[
          Expanded(
            child: Tooltip(
              message: labels[index],
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onPressed(index),
                child: SizedBox(
                  height: 34,
                  child: Center(
                    child: SvgPicture.asset(
                      'assets/icons/${icons[index]}.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        Color(0xffaeb0b7),
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (index != icons.length - 1) const SizedBox(width: 2),
        ],
      ],
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.padMode, required this.onChanged});

  final bool padMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xff242427),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeOption(
            label: 'Flechas',
            selected: !padMode,
            onTap: () => onChanged(false),
          ),
          _ModeOption(
            label: 'Pad',
            selected: padMode,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: context.uiQuickMotion,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xff414146) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: selected ? const Color(0xfff1f1f3) : const Color(0xff898990),
          ),
        ),
      ),
    );
  }
}

class _PrecisionPad extends StatefulWidget {
  const _PrecisionPad({
    super.key,
    required this.onMove,
    required this.sensitivity,
    required this.onSensitivityChanged,
  });

  final void Function(double dx, double dy) onMove;
  final double sensitivity;
  final ValueChanged<double> onSensitivityChanged;

  @override
  State<_PrecisionPad> createState() => _PrecisionPadState();
}

class _PrecisionPadState extends State<_PrecisionPad> {
  static const _relativePointer = MethodChannel(
    'vectory.ui_lab/relative_pointer',
  );
  Offset _indicator = Offset.zero;
  bool _relativeActive = false;

  bool get _supportsRelativePointer =>
      defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    _relativePointer.setMethodCallHandler(_handleNativeCall);
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    if (_relativeActive) {
      _relativePointer.invokeMethod<void>('stop');
    }
    _relativePointer.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _handleNativeCall(MethodCall call) async {
    if (!mounted) return;
    if (call.method == 'delta') {
      final delta = (call.arguments as List<Object?>).cast<num>();
      _applyDelta(delta[0].toDouble(), delta[1].toDouble());
    } else if (call.method == 'released') {
      setState(() {
        _relativeActive = false;
        _indicator = Offset.zero;
      });
    }
  }

  bool _handleKey(KeyEvent event) {
    if (!_relativeActive ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    _stopRelativePointer();
    return true;
  }

  void _applyDelta(double dx, double dy) {
    widget.onMove(dx * widget.sensitivity * .12, dy * widget.sensitivity * .12);
    setState(() {
      _indicator += Offset(dx, dy);
      _indicator = Offset(
        _indicator.dx.clamp(-105, 105),
        _indicator.dy.clamp(-49, 49),
      );
    });
  }

  Future<void> _startRelativePointer() async {
    if (!_supportsRelativePointer || _relativeActive) return;
    setState(() => _relativeActive = true);
    try {
      await _relativePointer.invokeMethod<void>('start');
    } on PlatformException {
      if (mounted) setState(() => _relativeActive = false);
    }
  }

  Future<void> _stopRelativePointer() async {
    if (!_relativeActive) return;
    setState(() {
      _relativeActive = false;
      _indicator = Offset.zero;
    });
    await _relativePointer.invokeMethod<void>('stop');
  }

  void _scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final currentIndex = _padSensitivities.indexOf(widget.sensitivity);
    final direction = event.scrollDelta.dy > 0 ? -1 : 1;
    final nextIndex = (currentIndex + direction).clamp(
      0,
      _padSensitivities.length - 1,
    );
    widget.onSensitivityChanged(_padSensitivities[nextIndex]);
  }

  @override
  Widget build(BuildContext context) {
    final pad = Listener(
      onPointerSignal: _scroll,
      child: MouseRegion(
        cursor: _relativeActive
            ? SystemMouseCursors.none
            : SystemMouseCursors.move,
        child: GestureDetector(
          onPanStart: (_) => _startRelativePointer(),
          onPanUpdate: (details) {
            if (!_relativeActive) {
              _applyDelta(details.delta.dx, details.delta.dy);
            }
          },
          onPanEnd: (_) {
            if (_relativeActive) {
              _stopRelativePointer();
            } else {
              setState(() => _indicator = Offset.zero);
            }
          },
          onPanCancel: () {
            if (_relativeActive) _stopRelativePointer();
          },
          onDoubleTap: () => setState(() => _indicator = Offset.zero),
          child: Container(
            height: 126,
            decoration: BoxDecoration(
              color: const Color(0xff222225),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xff303034)),
            ),
            child: Stack(
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: _PadPainter()),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xff343439),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '${widget.sensitivity.toStringAsFixed(widget.sensitivity < 1 ? 1 : 0)} px',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xffc4c4ca),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Transform.translate(
                    offset: _indicator,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: context.uiColors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: context.uiColors.accentSoft,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: context.uiColors.accent.withValues(
                              alpha: .4,
                            ),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: 10,
                  bottom: 8,
                  child: Text(
                    'Arrastra · rueda para ajustar · Esc libera',
                    style: TextStyle(fontSize: 9.5, color: Color(0xff77777e)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return pad;
  }
}

class _PadPainter extends CustomPainter {
  const _PadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xff2d2d31)
      ..strokeWidth = 1;
    final axis = Paint()
      ..color = const Color(0xff48484f)
      ..strokeWidth = 1;
    for (var x = 24.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 24.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      axis,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      axis,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ArrowNudge extends StatelessWidget {
  const _ArrowNudge({super.key, required this.onMove});

  final void Function(double dx, double dy) onMove;

  @override
  Widget build(BuildContext context) {
    Widget button(String label, double dx, double dy) => InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => onMove(dx, dy),
      child: Container(
        width: 42,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xff303034),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 17, color: Color(0xffd7d7dc)),
        ),
      ),
    );
    return Container(
      height: 126,
      decoration: BoxDecoration(
        color: const Color(0xff222225),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xff303034)),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            button('↑', 0, -1),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                button('←', -1, 0),
                const SizedBox(width: 50),
                button('→', 1, 0),
              ],
            ),
            const SizedBox(height: 4),
            button('↓', 0, 1),
          ],
        ),
      ),
    );
  }
}

class _InspectorValueField extends StatelessWidget {
  const _InspectorValueField({
    required this.controller,
    required this.label,
    required this.onSubmitted,
    this.leadingLabel,
  });

  final TextEditingController controller;
  final String label;
  final String? leadingLabel;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 12, right: 10),
      decoration: BoxDecoration(
        color: const Color(0xff242427),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          if (leadingLabel != null) ...[
            Text(
              leadingLabel!,
              style: const TextStyle(fontSize: 11, color: Color(0xff8f8f96)),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
              ],
              onSubmitted: onSubmitted,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              color: Color(0xff8f8f96),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RatioLock extends StatelessWidget {
  const _RatioLock({required this.locked, required this.onTap});

  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: locked ? 'Desbloquear proporción' : 'Bloquear proporción',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: locked ? const Color(0xff3b334b) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            locked ? Icons.link_rounded : Icons.link_off_rounded,
            size: 16,
            color: locked
                ? context.uiColors.accentSoft
                : const Color(0xff85858c),
          ),
        ),
      ),
    );
  }
}

class _CanvasBackdrop extends StatelessWidget {
  const _CanvasBackdrop({required this.documentName});

  final String documentName;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _GridPainter()),
        const Positioned.fill(child: CanvasSelectionDemo()),
        Positioned(
          top: 22,
          right: 25,
          child: Text(
            'UI LAB  /  ${documentName.toUpperCase()}',
            style: const TextStyle(
              color: Color(0xff45454b),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xff111113),
    );
    final paint = Paint()
      ..color = const Color(0xff1d1d20)
      ..strokeWidth = 1;
    const spacing = 28.0;
    for (var x = 0.0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
