import 'dart:async';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../application/editor_controller.dart';
import '../application/fill_library_controller.dart';
import '../core/library/fill_library.dart';
import '../infrastructure/persistence/fill_library_store.dart';
import '../application/editor_workspace.dart';
import '../application/transform_handle.dart';
import '../core/export/document_export.dart';
import '../core/model/vectory_document.dart';
import '../infrastructure/image_import.dart';
import '../rendering/document_glass_renderer.dart';
import '../rendering/document_image_cache.dart';
import 'document_painter.dart';
import 'editor_camera.dart';
import 'editor_color_picker.dart';
import 'editor_border_picker.dart';
import 'editor_effects_menu.dart';
import 'editor_icons.dart';
import 'editor_inspector.dart';
import 'editor_shell_controls.dart';
import 'editor_shell_style.dart';
import 'editor_sidebar.dart';
import 'editor_top_bar.dart';
import 'editor_text_controls.dart';
import 'editor_tool.dart';
import 'editor_workspace_home.dart';
import 'editor_menu.dart';
import 'selection_geometry.dart';
import 'window_chrome.dart';

const _desktopSidebarBreakpoint = 900.0;

enum _CanvasAction { copy, paste, delete, toggleSelection }

final class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    this.controller,
    this.fillLibrary,
    this.startupWarning,
  });
  final FillLibraryController? fillLibrary;
  final String? startupWarning;

  final EditorController? controller;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

final class _EditorScreenState extends State<EditorScreen>
    with WidgetsBindingObserver {
  late final EditorWorkspace _workspace = EditorWorkspace(
    widget.controller ?? EditorController(),
    ownsInitial: widget.controller == null,
  );
  EditorController get _controller =>
      _workspace.active ?? _workspace.documents.first;
  late final FillLibraryController _library =
      widget.fillLibrary ??
      FillLibraryController(
        createStore: widget.controller == null
            ? createAppFillLibraryStore
            : null,
      );
  bool _layersPanelVisible = true;
  bool _resizingLayers = false;
  bool _closingWindow = false;
  bool _exitRequested = false;
  bool _mobileLayersOpen = false;
  bool? _wasMobile;
  double _layersWidth = EditorShellStyle.layersWidth;
  EditorCanvasMode? _desktopSection = EditorCanvasMode.move;
  EditorCanvasMode _lastDesktopSection = EditorCanvasMode.move;
  EditorCanvasMode? _mobileSection = EditorCanvasMode.move;
  EditorCanvasMode _lastMobileSection = EditorCanvasMode.move;
  bool get _hasTextTool =>
      _controller.selectedNode is TextNode &&
      _controller.selectedNodeIds.length == 1;

  EditorCanvasMode? _availableMode(EditorCanvasMode? mode) =>
      mode == EditorCanvasMode.text && !_hasTextTool
      ? EditorCanvasMode.move
      : mode;
  (EditorController, String, NodeCorner)? _activeCorner;

  NodeCorner? get _selectedCorner => switch (_activeCorner) {
    (final controller, final id, final corner)
        when controller == _controller && id == _controller.selectedNodeId =>
      corner,
    _ => null,
  };

  void _selectCorner(NodeCorner? corner) {
    final id = _controller.selectedNodeId;
    final next = corner == null || id == null
        ? null
        : (_controller, id, corner);
    if (_activeCorner != next) setState(() => _activeCorner = next);
  }

  final Map<EditorController, EditorCamera> _cameras = {};
  final GlobalKey _workspaceKey = GlobalKey();
  final FocusNode _canvasKeys = FocusNode(debugLabel: 'Editor canvas actions');
  List<DocumentNode> _copiedNodes = const [];
  String? _clipboardMarker;
  Future<void>? _clipboardWrite;
  final Object _colorPickerGroup = Object();
  _ColorEditSession? _colorEdit;
  _BorderEditSession? _borderEdit;
  double _borderPanelTop = 12;
  double _colorPanelTop = 12;
  bool _importingImages = false;
  EditorCamera get _camera =>
      _cameras.putIfAbsent(_controller, EditorCamera.new);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WindowChrome.setCloseHandler(_requestCloseWindow);
    _workspace.addListener(_syncColorEditor);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_workspace.home.flush());
      unawaited(_library.flush());
      if (!_closingWindow) unawaited(_workspace.flushRecoveries());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mobile = MediaQuery.sizeOf(context).width < _desktopSidebarBreakpoint;
    if (_wasMobile != mobile) {
      _mobileLayersOpen = false;
      if (_colorEdit != null || _borderEdit != null) {
        if (mobile) {
          _mobileSection = _lastMobileSection = EditorCanvasMode.style;
        } else {
          _desktopSection = _lastDesktopSection = EditorCanvasMode.style;
        }
      }
      _wasMobile = mobile;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WindowChrome.setCloseHandler(null);
    _workspace.removeListener(_syncColorEditor);
    final colorEdit = _colorEdit;
    _colorEdit = null;
    if (colorEdit != null && colorEdit.controller.isEditingColor) {
      colorEdit.controller.cancelDrag(notify: false);
    }
    final borderEdit = _borderEdit;
    _borderEdit = null;
    if (borderEdit != null && borderEdit.controller.isEditingBorder) {
      borderEdit.controller.cancelDrag(notify: false);
    }
    for (final camera in _cameras.values) {
      camera.dispose();
    }
    if (widget.fillLibrary == null) _library.dispose();
    _canvasKeys.dispose();
    _workspace.dispose();
    super.dispose();
  }

  KeyEventResult _handleCanvasKey(FocusNode _, KeyEvent event) {
    final controller = _workspace.active;
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (controller == null ||
        _workspace.isHome ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        focusContext?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (keyboard.isAltPressed) {
      final mode = switch (key) {
        LogicalKeyboardKey.digit1 => EditorCanvasMode.move,
        LogicalKeyboardKey.digit2 => EditorCanvasMode.size,
        LogicalKeyboardKey.digit3 => EditorCanvasMode.style,
        LogicalKeyboardKey.digit4 => EditorCanvasMode.vector,
        LogicalKeyboardKey.digit5 when _hasTextTool => EditorCanvasMode.text,
        _ => null,
      };
      if (mode == null || event is! KeyDownEvent) return KeyEventResult.ignored;
      if (_wasMobile == true) {
        _selectMobileSection(mode);
      } else {
        _selectDesktopSection(mode);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape &&
        controller.isDragging &&
        !controller.isEditingAppearance) {
      controller.cancelDrag();
      return KeyEventResult.handled;
    }
    if (keyboard.isControlPressed || keyboard.isMetaPressed) {
      if (event is! KeyDownEvent || keyboard.isShiftPressed) {
        return KeyEventResult.ignored;
      }
      if (key == LogicalKeyboardKey.keyC) {
        if (controller.selectedNodeIds.isEmpty) return KeyEventResult.ignored;
        unawaited(_copyCanvasSelection(controller));
      } else if (key == LogicalKeyboardKey.keyV) {
        unawaited(_pasteCanvasSelection());
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      if (event is! KeyDownEvent || !controller.canDeleteSelection) {
        return KeyEventResult.ignored;
      }
      _finishAppearanceEdit(apply: true);
      controller.deleteSelection();
      return KeyEventResult.handled;
    }
    final direction = switch (key) {
      LogicalKeyboardKey.arrowLeft => (-1.0, 0.0),
      LogicalKeyboardKey.arrowRight => (1.0, 0.0),
      LogicalKeyboardKey.arrowUp => (0.0, -1.0),
      LogicalKeyboardKey.arrowDown => (0.0, 1.0),
      _ => null,
    };
    if (direction == null || !controller.canMoveSelection) {
      return KeyEventResult.ignored;
    }
    _finishAppearanceEdit(apply: true);
    final step = keyboard.isShiftPressed ? 10 : 1;
    controller.nudgeSelection(x: direction.$1 * step, y: direction.$2 * step);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () =>
            _saveDocument(),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true): () =>
            _openDocument(),
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
            _undo(),
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
            _redo(),
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): () =>
            _redo(),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          _finishAppearanceEdit(apply: true);
          _workspace.createDocument();
        },
        const SingleActivator(LogicalKeyboardKey.keyW, control: true): () {
          if (_workspace.active case final active?) _closeTab(active);
        },
      },
      child: Focus(
        focusNode: _canvasKeys,
        autofocus: true,
        onKeyEvent: _handleCanvasKey,
        child: AnimatedBuilder(
          animation: _workspace,
          builder: (context, _) {
            final desktopLayout =
                MediaQuery.sizeOf(context).width >= _desktopSidebarBreakpoint;
            return PopScope(
              canPop: _colorEdit == null && _borderEdit == null,
              onPopInvokedWithResult: (didPop, result) {
                if (!didPop && (_colorEdit != null || _borderEdit != null)) {
                  if (_borderEdit?.pickerKey.currentState?.cancelInnerEdit() !=
                      true) {
                    _finishAppearanceEdit(apply: false);
                  }
                }
              },
              child: Scaffold(
                body: Column(
                  children: [
                    EditorTopBar(
                      controller: _controller,
                      workspace: _workspace,
                      onCloseTab: _closeTab,
                      onOpen: _openDocument,
                      onSave: _saveDocument,
                      onExport: _exportDocument,
                      onCloseWindow: _requestCloseWindow,
                      onRecoveryStatus: _showRecoveryStatus,
                    ),
                    if (widget.startupWarning case final warning?)
                      Material(
                        key: const Key('startup-warning'),
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    warning,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onErrorContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: _workspace.isHome
                          ? EditorWorkspaceHome(workspace: _workspace)
                          : DropTarget(
                              onDragDone: (details) => _runImageImport(
                                (add) async {
                                  for (final file
                                      in details.files
                                          .whereType<DropItemFile>()) {
                                    await add(file);
                                  }
                                },
                                dropPoint: _camera.geometry.toDocument(
                                  details.localPosition,
                                ),
                              ),
                              child: desktopLayout
                                  ? _buildDesktopWorkspace(context)
                                  : _buildMobileWorkspace(context),
                            ),
                    ),
                    if (!desktopLayout && !_workspace.isHome)
                      EditorMobileToolDock(
                        activeSection: _availableMode(_mobileSection),
                        showTextTool: _hasTextTool,
                        layersOpen: _mobileLayersOpen,
                        onLayers: _toggleMobileLayers,
                        onSelected: _selectMobileSection,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDesktopWorkspace(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth =
            (constraints.maxWidth -
                    (_desktopSection == null
                        ? 0
                        : EditorShellStyle.inspectorWidth) -
                    280)
                .clamp(
                  EditorShellStyle.minLayersWidth,
                  EditorShellStyle.maxLayersWidth,
                )
                .toDouble();
        final panelWidth =
            _layersWidth.clamp(EditorShellStyle.minLayersWidth, maxWidth) - 8;
        final left = _layersPanelVisible ? panelWidth + 8 : 0.0;
        final right = _desktopSection == null
            ? 0.0
            : EditorShellStyle.inspectorWidth;
        final visibleArea = Rect.fromLTRB(
          left,
          0,
          constraints.maxWidth - right,
          constraints.maxHeight,
        );
        _camera.initialize(
          visibleArea,
          _controller.document.activeArtboard.size,
        );
        return Stack(
          key: _workspaceKey,
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: EditorShellStyle.colorsOf(context).canvas,
                child: ClipRect(
                  key: const Key("canvas-clip"),
                  child: _EditorViewport(
                    controller: _controller,
                    camera: _camera,
                    textBarArea: visibleArea,
                    mode: _availableMode(_lastDesktopSection)!,
                    activeCorner: _selectedCorner,
                    onCornerSelected: _selectCorner,
                    onEditColor: _openColorPicker,
                    colorPickerGroup: _colorPickerGroup,
                    onFocus: _canvasKeys.requestFocus,
                    onContextMenu: _openCanvasMenu,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: panelWidth + 8,
              child: ClipRect(
                child: AnimatedSlide(
                  duration: _resizingLayers
                      ? Duration.zero
                      : EditorShellStyle.motion(context),
                  curve: Curves.easeOutCubic,
                  offset: Offset(_layersPanelVisible ? 0 : -1, 0),
                  child: ExcludeFocus(
                    excluding: !_layersPanelVisible,
                    child: IgnorePointer(
                      ignoring: !_layersPanelVisible,
                      child: SizedBox(
                        key: const Key('persistent-layers-panel'),
                        width: panelWidth + 8,
                        child: Row(
                          children: [
                            SizedBox(
                              width: panelWidth,
                              child: EditorSidebar(
                                controller: _controller,
                                onImportImage: _pickImages,
                              ),
                            ),
                            _LayersResizeHandle(
                              width: panelWidth,
                              maxWidth: maxWidth - 8,
                              onResize: (value) =>
                                  setState(() => _layersWidth = value + 8),
                              onResizeStart: () =>
                                  setState(() => _resizingLayers = true),
                              onResizeEnd: () =>
                                  setState(() => _resizingLayers = false),
                              onReset: () => setState(
                                () =>
                                    _layersWidth = EditorShellStyle.layersWidth,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              top: 12,
              left: left + 12,
              child: _CanvasButton(
                key: const Key('layers-button'),
                icon: EditorGlyph.layers,
                selected: _layersPanelVisible,
                tooltip: _layersPanelVisible
                    ? 'Ocultar capas'
                    : 'Mostrar capas',
                onPressed: () =>
                    setState(() => _layersPanelVisible = !_layersPanelVisible),
              ),
            ),
            AnimatedPositioned(
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              right: right + 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: EditorToolRail(
                  activeSection: _availableMode(_desktopSection),
                  showTextTool: _hasTextTool,
                  onSelected: _selectDesktopSection,
                ),
              ),
            ),
            AnimatedPositioned(
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              left: left,
              right: right,
              bottom: 16,
              child: Center(
                child: EditorCreationDock(
                  onCursor: () => _controller.selectNode(null),
                  onRectangle: _controller.addRectangle,
                  onShape: _controller.addShape,
                  onText: _controller.addText,
                  onGroup: _controller.addGroup,
                  onImage: _pickImages,
                ),
              ),
            ),
            AnimatedPositioned(
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              left: left,
              right: right,
              top: 12,
              child: Center(
                child: EditorZoomControl(
                  camera: _camera,
                  anchor: visibleArea.center,
                  onFit: () => _camera.fit(
                    visibleArea,
                    _controller.document.activeArtboard.size,
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              right: _desktopSection == null
                  ? -EditorShellStyle.inspectorWidth
                  : 0,
              top: 0,
              bottom: 0,
              width: EditorShellStyle.inspectorWidth,
              child: ExcludeFocus(
                excluding: _desktopSection == null,
                child: IgnorePointer(
                  ignoring: _desktopSection == null,
                  child: SizedBox(
                    key: const Key('desktop-inspector-panel'),
                    width: EditorShellStyle.inspectorWidth,
                    child: _desktopSection == null
                        ? null
                        : EditorInspectorPanel(
                            controller: _controller,
                            mode: _availableMode(_desktopSection)!,
                            activeCorner: _selectedCorner,
                            onCornerSelected: _selectCorner,
                            onEditEffects: _openInspectorEffects,
                            onEditColor: _openColorPicker,
                            onEditBorder: (index, anchor) =>
                                _openBorderPicker(anchor, index: index),
                            onAddBorder: (anchor) =>
                                _openBorderPicker(anchor, add: true),
                            onRemoveBorder: _removeBorder,
                            colorPickerGroup: _colorPickerGroup,
                          ),
                  ),
                ),
              ),
            ),
            if (_colorEdit != null) _floatingColorPanel(constraints),
            if (_borderEdit != null) _floatingBorderPanel(constraints),
          ],
        );
      },
    );
  }

  Widget _buildMobileWorkspace(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDrawerWidth = constraints.maxWidth > 32
            ? constraints.maxWidth - 32
            : 0.0;
        final drawerWidth = (constraints.maxWidth * .78)
            .clamp(0.0, 310.0)
            .clamp(0.0, maxDrawerWidth);
        final maxToolHeight = constraints.maxHeight > 64
            ? constraints.maxHeight - 64
            : 0.0;
        final toolHeight = (constraints.maxHeight * .45)
            .clamp(180.0, 335.0)
            .clamp(0.0, maxToolHeight);
        _camera.initialize(
          Offset.zero & constraints.biggest,
          _controller.document.activeArtboard.size,
        );
        return Stack(
          key: _workspaceKey,
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: EditorShellStyle.colorsOf(context).canvas,
                child: ClipRect(
                  key: const Key("canvas-clip"),
                  child: _EditorViewport(
                    controller: _controller,
                    camera: _camera,
                    textBarArea: _mobileLayersOpen
                        ? Rect.zero
                        : Rect.fromLTWH(
                            0,
                            0,
                            constraints.maxWidth,
                            constraints.maxHeight -
                                (_mobileSection == null ? 0 : toolHeight),
                          ),
                    mode: _availableMode(_lastMobileSection)!,
                    activeCorner: _selectedCorner,
                    onCornerSelected: _selectCorner,
                    onEditColor: _openColorPicker,
                    colorPickerGroup: _colorPickerGroup,
                    onFocus: _canvasKeys.requestFocus,
                    onContextMenu: _openCanvasMenu,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: toolHeight,
              child: _mobileSection == null || _mobileLayersOpen
                  ? const SizedBox.shrink(key: Key('mobile-inspector-hidden'))
                  : EditorInspectorPanel(
                      key: const Key('mobile-inspector-panel'),
                      controller: _controller,
                      mode: _availableMode(_mobileSection)!,
                      activeCorner: _selectedCorner,
                      onCornerSelected: _selectCorner,
                      onEditEffects: _openInspectorEffects,
                      compact: true,
                      onEditColor: _openColorPicker,
                      onEditBorder: (index, anchor) =>
                          _openBorderPicker(anchor, index: index),
                      onAddBorder: (anchor) =>
                          _openBorderPicker(anchor, add: true),
                      onRemoveBorder: _removeBorder,
                      colorPickerGroup: _colorPickerGroup,
                    ),
            ),
            IgnorePointer(
              ignoring: !_mobileLayersOpen,
              child: AnimatedOpacity(
                opacity: _mobileLayersOpen ? 1 : 0,
                duration: EditorShellStyle.motion(context),
                child: GestureDetector(
                  onTap: _toggleMobileLayers,
                  child: const ColoredBox(
                    color: Color(0x77000000),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              key: const Key('mobile-layers-panel'),
              duration: EditorShellStyle.motion(context),
              curve: Curves.easeOutCubic,
              left: _mobileLayersOpen ? 0 : -drawerWidth - 12,
              top: 0,
              bottom: 0,
              width: drawerWidth,
              child: Material(
                elevation: 12,
                color: EditorShellStyle.colorsOf(context).panel,
                child: EditorSidebar(
                  controller: _controller,
                  onImportImage: _pickImages,
                ),
              ),
            ),
            if (_colorEdit != null)
              _floatingColorPanel(constraints, mobileToolHeight: toolHeight),
            if (_borderEdit != null)
              _floatingBorderPanel(constraints, mobileToolHeight: toolHeight),
          ],
        );
      },
    );
  }

  Widget _floatingColorPanel(
    BoxConstraints constraints, {
    double? mobileToolHeight,
  }) {
    final session = _colorEdit!;
    final desktop = mobileToolHeight == null;
    final right = desktop ? EditorShellStyle.inspectorWidth + 8 : 8.0;
    final width = math.min(
      300.0,
      math.max(1.0, constraints.maxWidth - right - 8),
    );
    final height = math.min(
      gradientOf(session.controller.selectedNode!) == null ? 520.0 : 660.0,
      math.max(1.0, constraints.maxHeight - 16),
    );
    final top =
        (desktop
                ? _colorPanelTop
                : constraints.maxHeight - mobileToolHeight - height - 8)
            .clamp(8.0, math.max(8.0, constraints.maxHeight - height - 8))
            .toDouble();
    return Positioned(
      right: right,
      top: top,
      width: width,
      height: height,
      child: TapRegion(
        groupId: _colorPickerGroup,
        onTapOutside: (_) => _finishAppearanceEdit(apply: true),
        child: EditorColorPicker(
          key: ValueKey(session),
          initialColor: session.color,
          library: _library,
          onFillChanged: (fill) {
            if (_colorEdit == session) {
              session.controller.previewFill(fill.color, fill.gradient);
            }
          },
          initialTexture: session.texture,
          initialTextureLayers: session.textureLayers,
          initialIncludeBaseColor: session.includeBaseColor,
          onTextureLayersChanged: (layers, baseColor, includeBaseColor) {
            if (_colorEdit == session) {
              session.controller.previewFill(
                baseColor,
                null,
                textureLayers: layers,
                includeBaseColor: includeBaseColor,
              );
            }
          },
          loadTexture: _loadTexture,
          initialGradient: session.gradient,
          onGradientChanged: (gradient) {
            if (_colorEdit == session) {
              session.controller.previewGradient(gradient);
            }
          },
          onChanged: (color) {
            if (_colorEdit == session) {
              session.controller.previewColor(ArgbColor(color.toARGB32()));
            }
          },
          onApply: (_) => _finishAppearanceEdit(apply: true),
          onCancel: () => _finishAppearanceEdit(apply: false),
        ),
      ),
    );
  }

  void _openColorPicker(Offset anchor) {
    unawaited(_library.initialize());
    if (_colorEdit != null) {
      _finishAppearanceEdit(apply: true);
      return;
    }
    _finishBorderEdit(apply: true);
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    final controller = _controller;
    if (controller.isDragging) return;
    final node = controller.selectedNode;
    final color = switch (node) {
      RectangleNode(:final fill) || ShapeNode(:final fill) => fill,
      TextNode(:final color) => color,
      _ => null,
    };
    if (node == null || color == null || !controller.beginColorEdit()) return;
    final box = _workspaceKey.currentContext?.findRenderObject();
    setState(() {
      _colorPanelTop = box is RenderBox ? box.globalToLocal(anchor).dy : 12;
      _colorEdit = _ColorEditSession(
        controller,
        node.id,
        Color(color.value),
        gradientOf(node),
        switch (node) {
          RectangleNode(:final texture) ||
          ShapeNode(:final texture) ||
          TextNode(:final texture) => texture,
          _ => null,
        },
        textureLayersOf(node),
        switch (node) {
          RectangleNode(:final includeBaseColor) ||
          ShapeNode(:final includeBaseColor) ||
          TextNode(:final includeBaseColor) => includeBaseColor,
          _ => false,
        },
      );
    });
  }

  void _finishColorEdit({required bool apply}) {
    final session = _colorEdit;
    if (session == null) return;
    if (apply) {
      FocusManager.instance.primaryFocus?.unfocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
    }
    // Clear the owner before notifying the workspace to avoid reentrant close.
    setState(() => _colorEdit = null);
    if (session.controller.isEditingColor) {
      if (apply) {
        session.controller.endColorEdit();
        final fill = savedFillOf(session.controller.selectedNode);
        final node = session.controller.selectedNode;
        final hasTexture = node != null && textureLayersOf(node).isNotEmpty;
        if (fill != null && !hasTexture) _library.remember(fill);
      } else {
        session.controller.cancelDrag();
      }
    }
  }

  Widget _floatingBorderPanel(
    BoxConstraints constraints, {
    double? mobileToolHeight,
  }) {
    final session = _borderEdit!;
    final desktop = mobileToolHeight == null;
    final right = desktop ? EditorShellStyle.inspectorWidth + 8 : 8.0;
    final width = math.min(
      300.0,
      math.max(1.0, constraints.maxWidth - right - 8),
    );
    final maxHeight = math.min(
      660.0,
      math.max(1.0, constraints.maxHeight - (mobileToolHeight ?? 0) - 16),
    );
    final top =
        (desktop
                ? _borderPanelTop
                : constraints.maxHeight - mobileToolHeight - maxHeight - 8)
            .clamp(8.0, math.max(8.0, constraints.maxHeight - maxHeight - 8))
            .toDouble();
    return Positioned(
      right: right,
      top: top,
      width: width,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: TapRegion(
          groupId: _colorPickerGroup,
          onTapOutside: (_) => _finishBorderEdit(apply: true),
          child: EditorBorderPicker(
            key: session.pickerKey,
            initialBorder: session.border,
            separateSides: session.separateSides,
            textNode: session.textFrame,
            number: session.index + 1,
            library: _library,
            loadTexture: _loadTexture,
            onChanged: (border) {
              if (_borderEdit == session) {
                final node = session.controller.selectedNode;
                if (node != null) {
                  final stack = [...bordersOf(node)];
                  if (session.index < stack.length) {
                    stack[session.index] = border;
                    session.controller.previewBorders(stack);
                  }
                }
              }
            },
            onApply: () => _finishBorderEdit(apply: true),
            onCancel: () => _finishBorderEdit(apply: false),
          ),
        ),
      ),
    );
  }

  void _openBorderPicker(Offset anchor, {int index = 0, bool add = false}) {
    final active = _borderEdit;
    if (active != null) {
      final same = active.index == index && !add;
      _finishBorderEdit(apply: true);
      if (same) return;
    }
    _finishColorEdit(apply: true);
    unawaited(_library.initialize());
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    final controller = _controller;
    if (controller.isDragging) return;
    final node = controller.selectedNode;
    if (node == null || node is GroupNode) return;
    final stack = [...bordersOf(node)];
    final create = add || stack.isEmpty;
    if (create && stack.length >= BorderStack.maximumBorders) return;
    if (!create && (index < 0 || index >= stack.length)) return;
    if (!controller.beginBorderEdit()) return;
    if (create) {
      index = stack.length;
      stack.add(
        NodeBorder(
          alignment: stack.isEmpty
              ? BorderAlignment.inside
              : BorderAlignment.outside,
          textTarget: node is TextNode && node.format == null
              ? TextBorderTarget.glyphs
              : TextBorderTarget.frame,
        ),
      );
    }
    final border = stack[index];
    final box = _workspaceKey.currentContext?.findRenderObject();
    setState(() {
      _borderPanelTop = box is RenderBox ? box.globalToLocal(anchor).dy : 12;
      _borderEdit = _BorderEditSession(
        controller,
        node.id,
        border,
        supportsBorderSides(node),
        node is TextNode && node.format == null,
        index,
      );
    });
    controller.previewBorders(stack);
  }

  void _finishBorderEdit({required bool apply}) {
    final session = _borderEdit;
    if (session == null) return;
    if (apply) {
      FocusManager.instance.primaryFocus?.unfocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
    }
    setState(() => _borderEdit = null);
    if (session.controller.isEditingBorder) {
      if (apply) {
        session.controller.endBorderEdit();
        final node = session.controller.selectedNode;
        if (node != null && session.index < bordersOf(node).length) {
          final border = bordersOf(node)[session.index];
          if (border.texture == null) {
            _library.remember(SavedFill(border.color, border.gradient));
          }
        }
      } else {
        session.controller.cancelDrag();
      }
    }
  }

  void _finishAppearanceEdit({required bool apply}) {
    _finishColorEdit(apply: apply);
    _finishBorderEdit(apply: apply);
  }

  void _removeBorder(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    final node = _controller.selectedNode;
    if (node == null || index < 0 || index >= bordersOf(node).length) return;
    final stack = [...bordersOf(node)]..removeAt(index);
    if (_borderEdit case final session?) {
      session.controller.previewBorders(stack);
      _finishBorderEdit(apply: true);
    } else {
      _finishColorEdit(apply: true);
      _controller.updateSelectedBorders(stack);
    }
  }

  void _syncColorEditor() {
    final border = _borderEdit;
    if (border != null &&
        (_workspace.isHome ||
            _workspace.active != border.controller ||
            border.controller.selectedNodeId != border.nodeId ||
            !border.controller.isEditingBorder)) {
      _finishBorderEdit(apply: false);
    }
    final session = _colorEdit;
    if (session != null &&
        (_workspace.isHome ||
            _workspace.active != session.controller ||
            session.controller.selectedNodeId != session.nodeId ||
            !session.controller.isEditingColor)) {
      _finishAppearanceEdit(apply: false);
    }
  }

  void _undo() {
    _finishAppearanceEdit(apply: true);
    _controller.undo();
  }

  void _redo() {
    _finishAppearanceEdit(apply: true);
    _controller.redo();
  }

  void _openInspectorEffects(Offset anchor) {
    _finishAppearanceEdit(apply: true);
    unawaited(
      showInspectorEffects(
        context: context,
        controller: _controller,
        anchor: anchor,
      ),
    );
  }

  void _selectDesktopSection(EditorCanvasMode section) {
    _prepareInspectorNavigation();
    setState(() {
      _desktopSection = _availableMode(_desktopSection) == section
          ? null
          : section;
      _lastDesktopSection = section;
    });
  }

  void _selectMobileSection(EditorCanvasMode section) {
    _prepareInspectorNavigation();
    setState(() {
      _mobileLayersOpen = false;
      _mobileSection = _availableMode(_mobileSection) == section
          ? null
          : section;
      _lastMobileSection = section;
    });
  }

  void _prepareInspectorNavigation() {
    _finishAppearanceEdit(apply: false);
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    if (_controller.isDragging) _controller.cancelDrag();
  }

  void _toggleMobileLayers() {
    _prepareInspectorNavigation();
    setState(() {
      _mobileLayersOpen = !_mobileLayersOpen;
      if (_mobileLayersOpen) _mobileSection = null;
    });
  }

  void _closeTab(EditorController controller) {
    _finishAppearanceEdit(apply: true);
    FocusManager.instance.primaryFocus?.unfocus();
    controller.cancelDrag();
    _workspace.closeTab(controller);
  }

  Future<_CloseDecision?> _confirmUnsaved({
    required String title,
    required String description,
    required bool canSave,
    String discardLabel = 'Cerrar sin guardar',
  }) => showEditorMenu<_CloseDecision>(
    context: context,
    anchor: Offset(MediaQuery.sizeOf(context).width - 302, 38),
    width: 294,
    items: [
      EditorMenuItem<_CloseDecision>(
        enabled: false,
        height: 88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              description,
              style: TextStyle(
                fontSize: 12,
                color: EditorShellStyle.colorsOf(context).muted,
              ),
            ),
          ],
        ),
      ),
      if (canSave)
        const EditorMenuItem(
          value: _CloseDecision.save,
          child: Text('Guardar y cerrar'),
        ),
      EditorMenuItem(value: _CloseDecision.discard, child: Text(discardLabel)),
      const EditorMenuItem(
        value: _CloseDecision.cancel,
        child: Text('Cancelar'),
      ),
    ],
  );

  Future<void> _saveDocument() async {
    _finishAppearanceEdit(apply: true);
    final controller = _controller;
    await controller.saveToStore();
    if (!mounted) return;
    _showMessage(controller.persistenceMessage);
  }

  Future<void> _requestCloseWindow() async {
    if (_closingWindow || _exitRequested) return;
    _closingWindow = true;
    try {
      await _workspace.pauseRecoveries();
      if (!mounted) return;
      await _closeWindowWhenReady();
    } finally {
      _closingWindow = false;
      if (mounted && !_exitRequested) _workspace.resumeRecoveries();
    }
  }

  Future<void> _closeWindowWhenReady() async {
    _finishAppearanceEdit(apply: true);
    FocusManager.instance.primaryFocus?.unfocus();
    final snapshots = {
      for (final document in _workspace.documents) document: document.document,
    };
    final dirty = _workspace.documents
        .where((document) => document.hasUnsavedChanges)
        .toList();
    if (dirty.isEmpty) {
      await _workspace.home.flush();
      if (_library.ready && !await _library.flush()) {
        if (mounted) _showMessage(_library.error!);
        return;
      }
      if (!mounted) return;
      if (_workspace.documents.any((document) => document.hasUnsavedChanges)) {
        _showMessage('Hay cambios nuevos sin guardar. Revisa antes de cerrar.');
        return;
      }
      _exitRequested = await WindowChrome.close();
      return;
    }
    final decision = await _confirmUnsaved(
      title: 'Cambios sin guardar',
      description:
          '${dirty.length} proyecto(s) con cambios. ¿Qué quieres hacer antes de cerrar Vectory?',
      canSave: dirty.every((document) => document.persistenceAvailable),
    );
    if (!mounted || decision == null || decision == _CloseDecision.cancel) {
      return;
    }
    if (decision == _CloseDecision.save) {
      for (final document in dirty) {
        if (!await document.saveToStore()) {
          if (mounted) _showMessage(document.persistenceMessage);
          return;
        }
      }
    }
    await _workspace.home.flush();
    if (_library.ready && !await _library.flush()) {
      if (mounted) _showMessage(_library.error!);
      return;
    }
    if (!mounted) return;
    final changedWhileClosing = decision == _CloseDecision.save
        ? _workspace.documents.any((document) => document.hasUnsavedChanges)
        : _workspace.documents.any(
            (document) => snapshots[document] != document.document,
          );
    if (changedWhileClosing) {
      _showMessage('Hay cambios nuevos sin guardar. Revisa antes de cerrar.');
      return;
    }
    if (decision == _CloseDecision.discard) {
      for (final document in dirty) {
        if (document.recoveryAvailable && !await document.discardRecovery()) {
          if (mounted) _showMessage(document.recoveryMessage);
          return;
        }
      }
      if (!mounted) return;
      if (_workspace.documents.any(
        (document) => snapshots[document] != document.document,
      )) {
        _showMessage('Hay cambios nuevos sin guardar. Revisa antes de cerrar.');
        return;
      }
    }
    _exitRequested = await WindowChrome.close();
  }

  Future<void> _showRecoveryStatus() async {
    final controller = _controller;
    if (controller.recoveryPhase == RecoveryPhase.failed) {
      await _workspace.retryRecovery(controller);
      if (!mounted) return;
    }
    _showMessage(controller.recoveryMessage);
  }

  Future<ImageTexture?> _loadTexture({
    required bool paste,
    ImageTexture? replacing,
  }) async {
    final controller = _workspace.active;
    if (controller == null) return null;
    try {
      final ImportedImage? image;
      if (paste) {
        image = await readClipboardImage();
        if (image == null && mounted) {
          _showMessage('No hay una imagen compatible en el portapapeles.');
        }
      } else {
        final file = await pickTextureFile();
        image = file == null ? null : await readImageFile(file);
      }
      if (image == null || !mounted || _workspace.active != controller) {
        return null;
      }
      if (!controller.canEmbedImage(image.texture, replacing: replacing)) {
        throw const FormatException(
          'El proyecto supera el límite de 32 MB de imágenes.',
        );
      }
      return image.texture;
    } catch (error) {
      _showImageError(error);
      return null;
    }
  }

  Future<void> _pickImages() => _runImageImport((add) async {
    for (final file in await pickImageFiles()) {
      await add(file);
    }
  });

  Future<void> _copyCanvasSelection(EditorController controller) async {
    _finishAppearanceEdit(apply: true);
    final nodes = controller.copySelection();
    if (nodes.isEmpty) return;
    _copiedNodes = nodes;
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final marker = 'Selección de Vectory ($timestamp)';
    _clipboardMarker = marker;
    final write = _writeClipboardMarker(marker);
    _clipboardWrite = write;
    await write;
  }

  Future<void> _writeClipboardMarker(String marker) async {
    try {
      await Clipboard.setData(ClipboardData(text: marker));
    } on PlatformException {
      if (_clipboardMarker == marker) _clipboardMarker = null;
    } on MissingPluginException {
      if (_clipboardMarker == marker) _clipboardMarker = null;
    }
  }

  Future<void> _pasteCanvasSelection({Vec2? center}) async {
    final controller = _workspace.active;
    if (controller == null) return;
    await _clipboardWrite;
    final nodes = _copiedNodes;
    final marker = _clipboardMarker;
    var pasteObjects = nodes.isNotEmpty;
    if (pasteObjects && marker != null) {
      try {
        final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
        pasteObjects = clipboard?.text == marker;
      } on PlatformException {
        // The editor can still paste its own selection if the OS read fails.
      } on MissingPluginException {
        // Some hosts only expose the in-app clipboard.
      }
    }
    if (!mounted || _workspace.active != controller) return;
    if (!pasteObjects) {
      await _pasteImage(center: center);
      return;
    }
    _finishAppearanceEdit(apply: true);
    if (!controller.pasteNodes(nodes, center: center)) {
      _showMessage('No se pudo pegar la selección en este proyecto.');
    }
  }

  Future<void> _openCanvasMenu(Vec2 point, Offset anchor) async {
    final controller = _workspace.active;
    if (controller == null) return;
    _finishAppearanceEdit(apply: true);
    final hit = controller.document.activeArtboard.hitTest(point);
    var hitId = hit?.id;
    final selected = controller.selectedNodeIds;
    while (hitId != null && !selected.contains(hitId)) {
      hitId = controller.document.locateNode(hitId)?.parentNodeId;
    }
    if (hitId == null) controller.selectNode(hit?.id);
    final hasSelection = controller.selectedNodeIds.isNotEmpty;
    EditorContextMenuItem<_CanvasAction> item(
      _CanvasAction action,
      String label,
      String icon, {
      bool enabled = true,
      bool destructive = false,
      String? shortcut,
    }) => EditorContextMenuItem(
      key: ValueKey('canvas-action-${action.name}'),
      value: action,
      enabled: enabled,
      label: label,
      icon: icon,
      destructive: destructive,
      shortcut: shortcut,
    );
    final shortcuts = defaultTargetPlatform == TargetPlatform.windows;
    final action = await showEditorContextMenu<_CanvasAction>(
      context: context,
      anchor: anchor,
      items: [
        if (hasSelection)
          item(
            _CanvasAction.copy,
            'Copiar',
            'lucide-copy',
            shortcut: shortcuts ? 'Ctrl+C' : null,
          ),
        item(
          _CanvasAction.paste,
          'Pegar',
          'lucide-clipboard',
          shortcut: shortcuts ? 'Ctrl+V' : null,
        ),
        if (hit != null &&
            selected.isNotEmpty &&
            (hitId == null || selected.length > 1))
          item(
            _CanvasAction.toggleSelection,
            hitId == null ? 'Añadir a la selección' : 'Quitar de la selección',
            hitId == null ? 'lucide-square-plus' : 'lucide-square-minus',
          ),
        if (hasSelection) ...[
          const EditorContextMenuDivider<_CanvasAction>(),
          item(
            _CanvasAction.delete,
            'Eliminar',
            'lucide-trash',
            enabled: controller.canDeleteSelection,
            destructive: true,
            shortcut: shortcuts ? 'Supr' : null,
          ),
        ],
      ],
    );
    if (!mounted || _workspace.active != controller) return;
    _canvasKeys.requestFocus();
    switch (action) {
      case _CanvasAction.copy:
        await _copyCanvasSelection(controller);
      case _CanvasAction.paste:
        await _pasteCanvasSelection(center: point);
      case _CanvasAction.delete:
        controller.deleteSelection();
      case _CanvasAction.toggleSelection:
        controller.selectNodes(
          hitId == null
              ? {...selected, hit!.id}
              : selected.where((id) => id != hitId),
        );
      case null:
        break;
    }
  }

  Future<void> _pasteImage({Vec2? center}) => _runImageImport((_) async {
    final controller = _workspace.active;
    final image = await readClipboardImage();
    if (!mounted || controller == null || _workspace.active != controller) {
      return;
    }
    if (image == null) {
      _showMessage('No hay una imagen compatible en el portapapeles.');
      return;
    }
    _finishAppearanceEdit(apply: true);
    controller.addImage(image.texture, image.size, image.name, center: center);
  });

  Future<void> _runImageImport(
    Future<void> Function(Future<void> Function(XFile) add) import, {
    Vec2? dropPoint,
  }) async {
    final controller = _workspace.active;
    if (_importingImages || controller == null || _workspace.isHome) return;
    _importingImages = true;
    var imagesAdded = 0;
    try {
      await import((file) async {
        try {
          final image = await readImageFile(file);
          if (!mounted ||
              _workspace.active != controller ||
              _workspace.isHome) {
            return;
          }
          _finishAppearanceEdit(apply: true);
          controller.addImage(
            image.texture,
            image.size,
            image.name,
            center: dropPoint == null
                ? null
                : Vec2(
                    dropPoint.x + imagesAdded * 20,
                    dropPoint.y + imagesAdded * 20,
                  ),
          );
          imagesAdded++;
        } catch (error) {
          _showImageError(error, fileName: file.name);
        }
      });
    } catch (error) {
      _showImageError(error);
    } finally {
      _importingImages = false;
    }
  }

  void _showImageError(Object error, {String? fileName}) {
    if (!mounted) return;
    final message = switch (error) {
      FormatException(:final message) => message,
      PlatformException(:final message?) => message,
      _ => 'No se pudo abrir la imagen.',
    };
    _showMessage(fileName == null ? message : '$fileName · $message');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _exportDocument(DocumentExportFormat format) async {
    _finishAppearanceEdit(apply: true);
    final controller = _controller;
    final result = await controller.exportDocument(format);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == null
              ? controller.exportMessage
              : '${format.label} exportado: ${result.path}',
        ),
      ),
    );
  }

  Future<void> _openDocument() async {
    _finishAppearanceEdit(apply: true);
    final controller = _controller;
    var discardUnsavedChanges = false;
    if (_controller.hasUnsavedChanges) {
      final confirmed = await _confirmUnsaved(
        title: 'Descartar cambios',
        description: 'El documento actual tiene cambios sin guardar. ¿Quieres abrir su copia local?',
        canSave: false,
        discardLabel: 'Descartar y abrir',
      );
      if (confirmed != _CloseDecision.discard || !mounted) {
        return;
      }
      discardUnsavedChanges = true;
    }
    await _workspace.pauseRecoveries();
    try {
      await controller.loadFromStore(
        discardUnsavedChanges: discardUnsavedChanges,
      );
    } finally {
      if (mounted) _workspace.resumeRecoveries();
    }
    if (mounted) _showMessage(controller.persistenceMessage);
  }
}

enum _CloseDecision { save, discard, cancel }

final class _BorderEditSession {
  _BorderEditSession(
    this.controller,
    this.nodeId,
    this.border,
    this.separateSides,
    this.textFrame,
    this.index,
  );
  final EditorController controller;
  final String nodeId;
  final NodeBorder border;
  final bool separateSides;
  final bool textFrame;
  final int index;
  final pickerKey = GlobalKey<EditorBorderPickerState>();
}

final class _ColorEditSession {
  const _ColorEditSession(
    this.controller,
    this.nodeId,
    this.color,
    this.gradient,
    this.texture,
    this.textureLayers,
    this.includeBaseColor,
  );
  final FillGradient? gradient;
  final ImageTexture? texture;
  final List<ImageTextureLayer> textureLayers;
  final bool includeBaseColor;
  final EditorController controller;
  final String nodeId;
  final Color color;
}

final class _CanvasButton extends StatelessWidget {
  const _CanvasButton({
    required this.icon,
    required this.selected,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final EditorGlyph icon;
  final bool selected;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: EditorShellStyle.colorsOf(context).floating,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: EditorShellStyle.colorsOf(context).border),
      ),
      child: IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
        padding: const EdgeInsets.all(10),
        onPressed: onPressed,
        icon: EditorIcon(
          icon,
          size: 17,
          color: selected
              ? Theme.of(context).colorScheme.primary
              : EditorShellStyle.colorsOf(context).muted,
        ),
      ),
    );
  }
}

final class _LayersResizeHandle extends StatefulWidget {
  const _LayersResizeHandle({
    required this.width,
    required this.maxWidth,
    required this.onResize,
    required this.onResizeStart,
    required this.onResizeEnd,
    required this.onReset,
  });

  final double width;
  final double maxWidth;
  final ValueChanged<double> onResize;
  final VoidCallback onResizeStart;
  final VoidCallback onResizeEnd;
  final VoidCallback onReset;

  @override
  State<_LayersResizeHandle> createState() => _LayersResizeHandleState();
}

final class _LayersResizeHandleState extends State<_LayersResizeHandle> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'Layers resize');

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void resizeBy(double delta) => widget.onResize(
      (widget.width + delta)
          .clamp(EditorShellStyle.minLayersWidth - 8, widget.maxWidth)
          .toDouble(),
    );
    return Semantics(
      label: 'Ancho del panel de capas',
      value: '${widget.width.round()} píxeles',
      increasedValue: '${(widget.width + 8).round()} píxeles',
      decreasedValue: '${(widget.width - 8).round()} píxeles',
      onIncrease: () => resizeBy(8),
      onDecrease: () => resizeBy(-8),
      child: Focus(
        focusNode: _focusNode,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            resizeBy(8);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            resizeBy(-8);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeLeftRight,
          child: Listener(
            onPointerDown: (_) => _focusNode.requestFocus(),
            child: GestureDetector(
              key: const Key('layers-resize-handle'),
              behavior: HitTestBehavior.opaque,
              onDoubleTap: widget.onReset,
              onHorizontalDragStart: (_) => widget.onResizeStart(),
              onHorizontalDragEnd: (_) => widget.onResizeEnd(),
              onHorizontalDragCancel: widget.onResizeEnd,
              onHorizontalDragUpdate: (details) => resizeBy(details.delta.dx),
              child: SizedBox(width: 8, height: double.infinity),
            ),
          ),
        ),
      ),
    );
  }
}

final class _EditorViewport extends StatefulWidget {
  const _EditorViewport({
    required this.controller,
    required this.camera,
    required this.textBarArea,
    required this.mode,
    required this.activeCorner,
    required this.onCornerSelected,
    required this.onEditColor,
    required this.colorPickerGroup,
    required this.onFocus,
    required this.onContextMenu,
  });

  final EditorController controller;
  final EditorCamera camera;
  final Rect textBarArea;
  final EditorCanvasMode mode;
  final NodeCorner? activeCorner;
  final ValueChanged<NodeCorner?> onCornerSelected;
  final ValueChanged<Offset> onEditColor;
  final Object colorPickerGroup;
  final VoidCallback onFocus;
  final void Function(Vec2 point, Offset anchor) onContextMenu;

  @override
  State<_EditorViewport> createState() => _EditorViewportState();
}

final class _EditorViewportState extends State<_EditorViewport> {
  final DocumentGlassRenderer _glassRenderer = DocumentGlassRenderer();
  final DocumentImageCache _imageCache = DocumentImageCache();
  Artboard? _preparedArtboard;
  bool _preparingImages = false;
  int _imageRevision = 0;
  String? _imageError;
  TransformHandle? _activeHandle;
  (String, TransformHandle)? _hoveredRadius;
  Vec2? _pointerDownPoint;
  bool _panning = false;
  bool _pinching = false;
  double _startZoom = 1;
  Offset _lastFocalPoint = Offset.zero;
  int _buttons = 0;
  bool _touch = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_scheduleImagePreparation);
    _scheduleImagePreparation();
  }

  @override
  void didUpdateWidget(_EditorViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) _hoveredRadius = null;
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_scheduleImagePreparation);
      widget.controller.addListener(_scheduleImagePreparation);
      _scheduleImagePreparation();
      _glassRenderer.dispose();
      _activeHandle = null;
      _hoveredRadius = null;
      _pointerDownPoint = null;
      _panning = _pinching = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scheduleImagePreparation);
    _imageCache.dispose();
    _glassRenderer.dispose();
    super.dispose();
  }

  void _scheduleImagePreparation() {
    if (_preparingImages) return;
    final controller = widget.controller;
    final artboard = controller.document.activeArtboard;
    if (identical(artboard, _preparedArtboard)) return;
    if (controller.isDragging) {
      final node = controller.selectedNode;
      final previous = node == null
          ? null
          : _preparedArtboard?.nodeById(node.id);
      if (node == null ||
          previous == null ||
          (!controller.isEditingColor && !controller.isEditingBorder)) {
        return;
      }
      if (!_textureLayerImagesChanged(
            textureLayersOf(previous),
            textureLayersOf(node),
          ) &&
          (!controller.isEditingBorder ||
              !_borderTexturesChanged(previous, node))) {
        return;
      }
    }
    _preparingImages = true;
    unawaited(
      Future.microtask(() async {
        try {
          if (!mounted) return;
          await _imageCache.prepareArtboard(artboard);
          _imageError = null;
        } catch (error) {
          if (!mounted) return;
          final message = error is FormatException
              ? error.message
              : 'No se pudieron cargar todas las imágenes del proyecto.';
          if (_imageError != message && widget.controller == controller) {
            _imageError = message;
            ScaffoldMessenger.maybeOf(context)
                ?.showSnackBar(SnackBar(content: Text(message)));
          }
        } finally {
          if (mounted) {
            setState(() {
              _preparingImages = false;
              _preparedArtboard = artboard;
              _imageRevision++;
            });
            _scheduleImagePreparation();
          }
        }
      }),
    );
  }

  bool _borderTexturesChanged(DocumentNode before, DocumentNode after) {
    final previous = bordersOf(before);
    final next = bordersOf(after);
    for (
      var index = 0;
      index < math.max(previous.length, next.length);
      index++
    ) {
      final oldBorder = index < previous.length ? previous[index] : null;
      final newBorder = index < next.length ? next[index] : null;
      if (oldBorder?.texture != newBorder?.texture ||
          _textureLayerImagesChanged(
            oldBorder?.textureLayers ?? const [],
            newBorder?.textureLayers ?? const [],
          )) {
        return true;
      }
    }
    return false;
  }

  bool _textureLayerImagesChanged(
    List<ImageTextureLayer> before,
    List<ImageTextureLayer> after,
  ) {
    if (before.length != after.length) return true;
    for (var index = 0; index < before.length; index++) {
      if (before[index].texture != after[index].texture) return true;
    }
    return false;
  }

  void _setHoveredRadius((String, TransformHandle)? target) {
    if (_hoveredRadius != target) {
      setState(() => _hoveredRadius = target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: widget.camera,
      builder: (context, _) {
        final geometry = widget.camera.geometry;
        final node = controller.selectedNode;
        final compactBar = EditorControlStyle.touchOf(context);
        Rect? textBar;
        if (node is TextNode &&
            controller.selectedNodeIds.length == 1 &&
            controller.canEditSelectedNode &&
            !controller.isDragging) {
          final bounds = node.worldBounds;
          textBar = _placeTextBar(
            Rect.fromLTRB(
              geometry.offset.dx + bounds.left * geometry.scale,
              geometry.offset.dy + bounds.top * geometry.scale,
              geometry.offset.dx + bounds.right * geometry.scale,
              geometry.offset.dy + bounds.bottom * geometry.scale,
            ),
            compact: compactBar,
          );
        }
        final showFillControl =
            textBar == null &&
            widget.mode == EditorCanvasMode.style &&
            controller.selectedNodeIds.length == 1 &&
            controller.canEditSelectedNode &&
            (node is RectangleNode || node is ShapeNode || node is TextNode);
        final fillControlPosition = !showFillControl || node == null
            ? null
            : node.localToWorld(
                Vec2(
                  math.max(0, node.size.width / 2 - 20 / geometry.scale),
                  -math.max(0.0, node.size.height / 2 - 20 / geometry.scale),
                ),
              );
        return Listener(
          onPointerDown: (event) {
            _buttons = event.buttons;
            _touch = event.kind == PointerDeviceKind.touch;
            _pointerDownPoint = geometry.toDocument(event.localPosition);
            _setHoveredRadius(null);
          },
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              GestureBinding.instance.pointerSignalResolver.register(event, (
                _,
              ) {
                if (HardwareKeyboard.instance.isControlPressed) {
                  widget.camera.zoomByWheel(
                    event.scrollDelta.dy,
                    event.localPosition,
                  );
                } else {
                  widget.camera.pan(-event.scrollDelta);
                }
              });
            }
          },
          child: GestureDetector(
            key: const Key('editor-viewport'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              widget.onFocus();
              final point = geometry.toDocument(details.localPosition);
              if (HardwareKeyboard.instance.isControlPressed ||
                  HardwareKeyboard.instance.isMetaPressed) {
                final hit = controller.document.activeArtboard.hitTest(point);
                if (hit != null) controller.toggleNodeSelection(hit.id);
                return;
              }
              final handle = hitTestSelectionHandle(
                controller.canEditSelectedNode ? controller.selectedNode : null,
                point,
                geometry.scale,
                mode: widget.mode,
                touch: _touch,
              );
              if (handle == null) {
                controller.selectAt(point);
              } else if (handle.corner case final corner?) {
                widget.onCornerSelected(corner);
              }
            },
            onSecondaryTapUp: (details) {
              widget.onContextMenu(
                geometry.toDocument(details.localPosition),
                details.globalPosition,
              );
            },
            onLongPressStart: (details) {
              widget.onContextMenu(
                geometry.toDocument(details.localPosition),
                details.globalPosition,
              );
            },
            onScaleStart: (details) {
              _lastFocalPoint = details.localFocalPoint;
              _startZoom = widget.camera.geometry.scale;
              _pinching = details.pointerCount > 1;
              _panning =
                  _pinching ||
                  (_buttons & kMiddleMouseButton) != 0 ||
                  HardwareKeyboard.instance.logicalKeysPressed.contains(
                    LogicalKeyboardKey.space,
                  );
              if (_panning) return;
              final point =
                  _pointerDownPoint ??
                  geometry.toDocument(details.localFocalPoint);
              _activeHandle = hitTestSelectionHandle(
                controller.canEditSelectedNode ? controller.selectedNode : null,
                point,
                geometry.scale,
                mode: widget.mode,
                touch: _touch,
              );
              if (_activeHandle case final handle?) {
                if (handle.corner case final corner?) {
                  widget.onCornerSelected(corner);
                }
                controller.beginTransform(handle, point, zoom: geometry.scale);
              } else {
                controller.beginDrag(point, zoom: geometry.scale);
              }
            },
            onScaleUpdate: (details) {
              if (details.pointerCount > 1 && !_pinching) {
                controller.cancelDrag();
                _activeHandle = null;
                _pinching = _panning = true;
                _startZoom = widget.camera.geometry.scale;
              }
              if (_panning) {
                widget.camera.pan(details.localFocalPoint - _lastFocalPoint);
                if (_pinching) {
                  widget.camera.zoomTo(
                    _startZoom * details.scale,
                    details.localFocalPoint,
                  );
                }
                _lastFocalPoint = details.localFocalPoint;
                return;
              }
              final point = widget.camera.geometry.toDocument(
                details.localFocalPoint,
              );
              final bypass = HardwareKeyboard.instance.isAltPressed;
              if (_activeHandle != null) {
                controller.updateTransform(point, bypassSnapping: bypass);
              } else {
                controller.updateDrag(point, bypassSnapping: bypass);
              }
            },
            onScaleEnd: (_) {
              if (_panning) {
                _panning = _pinching = false;
              } else if (_activeHandle != null) {
                controller.endTransform();
              } else {
                controller.endDrag();
              }
              _activeHandle = null;
              _pointerDownPoint = null;
            },
            child: MouseRegion(
              onHover: (event) {
                final node =
                    controller.canEditSelectedNode && !controller.isDragging
                    ? controller.selectedNode
                    : null;
                final handle = hitTestSelectionHandle(
                  node,
                  geometry.toDocument(event.localPosition),
                  geometry.scale,
                  mode: widget.mode,
                );
                _setHoveredRadius(
                  node != null && handle != null && handle.isRadius
                      ? (node.id, handle)
                      : null,
                );
              },
              onExit: (_) => _setHoveredRadius(null),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: DocumentPainter(
                      document: controller.document,
                      glassRenderer: _glassRenderer,
                      imageCache: _imageCache,
                      imageRevision: _imageRevision,
                      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                      geometry: geometry,
                      gridColor: EditorShellStyle.colorsOf(context).border
                          .withValues(alpha: .45),
                    ),
                    foregroundPainter: SelectionOverlayPainter(
                      artboard: controller.document.activeArtboard,
                      geometry: geometry,
                      selectedNodeId: controller.selectedNodeId,
                      selectedNodeIds: controller.selectedNodeIds,
                      hoveredRadiusHandle:
                          _hoveredRadius?.$1 == controller.selectedNodeId
                          ? _hoveredRadius?.$2
                          : null,
                      activeHandle: controller.isDragging
                          ? _activeHandle
                          : null,
                      activeCorner: widget.activeCorner,
                      mode: widget.mode,
                      snapGuides: controller.snapGuides,
                      selectionColor: Theme.of(context).colorScheme.primary,
                    ),
                    child: const SizedBox.expand(),
                  ),
                  if (fillControlPosition != null)
                    Positioned(
                      left:
                          geometry.offset.dx +
                          fillControlPosition.x * geometry.scale -
                          14,
                      top:
                          geometry.offset.dy +
                          fillControlPosition.y * geometry.scale -
                          14,
                      child: Builder(
                        builder: (context) => TapRegion(
                          groupId: widget.colorPickerGroup,
                          child: Material(
                            color: EditorShellStyle.colorsOf(context).floating,
                            shape: const CircleBorder(),
                            elevation: 3,
                            child: IconButton(
                              key: const Key('canvas-edit-fill'),
                              tooltip: 'Editar relleno',
                              constraints: const BoxConstraints.tightFor(
                                width: 28,
                                height: 28,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const EditorIcon(
                                EditorGlyph.style,
                                size: 16,
                              ),
                              onPressed: () {
                                final box = context.findRenderObject();
                                if (box is RenderBox) {
                                  widget.onEditColor(
                                    box.localToGlobal(Offset.zero),
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (textBar != null && node is TextNode)
                    Positioned.fromRect(
                      rect: textBar,
                      child: EditorCanvasTextBar(
                        key: ValueKey(('canvas-text-bar', node.id)),
                        controller: controller,
                        node: node,
                        onEditColor: widget.onEditColor,
                        colorPickerGroup: widget.colorPickerGroup,
                        compact: compactBar,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Rect? _placeTextBar(Rect selection, {required bool compact}) {
    final area = widget.textBarArea.deflate(8);
    final width = compact
        ? EditorCanvasTextBar.compactWidth
        : EditorCanvasTextBar.desktopWidth;
    final height = compact
        ? EditorCanvasTextBar.compactHeight
        : EditorCanvasTextBar.height;
    if (area.width < width || !selection.overlaps(area)) return null;
    const gap = 16.0;
    final above = selection.top - gap - height;
    final below = selection.bottom + gap;
    final top = above >= area.top
        ? above
        : below + height <= area.bottom
        ? below
        : null;
    if (top == null || top + height > area.bottom) return null;
    final left = (selection.center.dx - width / 2)
        .clamp(area.left, area.right - width)
        .toDouble();
    return Rect.fromLTWH(left, top, width, height);
  }
}
