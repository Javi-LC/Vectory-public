import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../application/editor_workspace.dart';
import '../application/workspace_home_controller.dart';
import '../core/model/vectory_document.dart';
import '../rendering/document_canvas_renderer.dart';
import 'home/home_style.dart';
import 'editor_menu.dart';
import 'home/home_outline_icon.dart';
part 'home/home_navigation.dart';
part 'home/home_sidebar.dart';
part 'home/home_creation.dart';
part 'home/home_collections.dart';
part 'home/home_content.dart';
part 'home/home_cards.dart';
part 'home/home_import.dart';

typedef _HomeSection = WorkspaceHomeSection;

enum _CreateMenuView { options, custom, presets, import }

typedef _ProjectSort = WorkspaceProjectSort;

enum _SortChoice { size, age, name, ascending, descending }

enum _HomeItemAction { open, newSubfolder, rename, duplicate, move, trash }

extension on _HomeSection {
  String get title => switch (this) {
    _HomeSection.projects => 'Proyectos',
    _HomeSection.templates => 'Plantillas',
    _HomeSection.components => 'Componentes',
    _HomeSection.trash => 'Papelera',
  };
}

class _LibrarySample {
  const _LibrarySample(this.id, this.name, this.folder, this.description);

  final String id;
  final String name;
  final String folder;
  final String description;
}

class EditorWorkspaceHome extends StatefulWidget {
  const EditorWorkspaceHome({
    super.key,
    required this.workspace,
    this.onOpenSettings,
  });

  final EditorWorkspace workspace;
  WorkspaceHomeController get controller => workspace.home;
  void onOpenProject(HomeProject project) =>
      workspace.activate(project.controller);
  final VoidCallback? onOpenSettings;

  @override
  State<EditorWorkspaceHome> createState() => _EditorWorkspaceHomeState();
}

abstract class _HomePageStateBase extends State<EditorWorkspaceHome>
    with SingleTickerProviderStateMixin {
  final _sidebarWidth = 276.0;
  List<HomeProject> get _trashSamples => widget.controller.trashedProjects;
  static const _templates = <_LibrarySample>[];
  static const _components = <_LibrarySample>[];
  final _presets = const [
    _CanvasPreset('Presentación', 1920, 1080, Icons.desktop_windows_rounded),
    _CanvasPreset('Publicación', 1080, 1080, Icons.crop_square_rounded),
    _CanvasPreset('Historia', 1080, 1920, Icons.smartphone_rounded),
  ];

  final ScrollController _recentScroll = ScrollController();
  late final ScrollController _treeScroll;
  final TextEditingController _search = TextEditingController();
  final MenuController _createMenuController = MenuController();
  late final AnimationController _drawerAnimation;
  late final Animation<Offset> _drawerSlide;
  final GlobalKey _folderFilterAnchor = GlobalKey();
  final Set<String> _expanded = {};
  final Set<String> _expandedLibraryFolders = {};
  _HomeSection _openSection = _HomeSection.projects;
  _HomeSection _viewSection = _HomeSection.projects;
  bool _showAll = true;
  String? _selectedFolderId;
  String? _editingNameKey;
  String? _selectedLibraryFolder;
  String? _selectedLibraryItem;
  bool _drawerOpen = false;
  bool _createProjectHovered = false;
  bool _createProjectMenuOpen = false;
  _CreateMenuView _createMenuView = _CreateMenuView.options;
  bool _listMode = false;
  bool _foldersExpanded = true;
  bool _allFoldersVisible = false;
  bool _projectsExpanded = true;
  _ProjectSort _projectSort = _ProjectSort.age;
  bool _sortAscending = false;

  @override
  void initState() {
    super.initState();
    final view = widget.controller.viewState;
    _viewSection = view.section;
    _openSection = view.section;
    _selectedFolderId = view.folderId;
    _showAll = view.showAll;
    _search.text = view.query;
    _listMode = view.listMode;
    _projectSort = view.sort;
    _sortAscending = view.ascending;
    _foldersExpanded = view.foldersExpanded;
    _projectsExpanded = view.projectsExpanded;
    _allFoldersVisible = view.allFoldersVisible;
    _expanded.addAll(view.expandedFolders);
    _treeScroll = ScrollController(initialScrollOffset: view.treeOffset);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _recentScroll.hasClients) {
        _recentScroll.jumpTo(
          view.recentOffset.clamp(0.0, _recentScroll.position.maxScrollExtent),
        );
      }
    });
    _drawerAnimation = AnimationController(
      vsync: this,
      duration: HomeMotion.drawer,
      reverseDuration: HomeMotion.panel,
    );
    _drawerSlide = Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _drawerAnimation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        );
  }

  @override
  void dispose() {
    final view = widget.controller.viewState;
    view.section = _viewSection;
    view.folderId = _selectedFolderId;
    view.showAll = _showAll;
    view.query = _search.text;
    view.listMode = _listMode;
    view.sort = _projectSort;
    view.ascending = _sortAscending;
    view.foldersExpanded = _foldersExpanded;
    view.projectsExpanded = _projectsExpanded;
    view.allFoldersVisible = _allFoldersVisible;
    view.expandedFolders = {..._expanded};
    if (_recentScroll.hasClients) view.recentOffset = _recentScroll.offset;
    if (_treeScroll.hasClients) {
      view.treeOffset = _treeScroll.positions.last.pixels;
    }
    _treeScroll.dispose();
    _drawerAnimation.dispose();
    _recentScroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _openDrawer() {
    setState(() => _drawerOpen = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      _drawerAnimation.value = 1;
    } else {
      _drawerAnimation.forward();
    }
  }

  void _closeDrawer() {
    _drawerOpen = false;
    if (MediaQuery.disableAnimationsOf(context)) {
      _drawerAnimation.value = 0;
    } else {
      _drawerAnimation.reverse();
    }
  }

  bool _inFolderTree(String? projectFolderId, String selectedId) {
    var current = projectFolderId;
    while (current != null) {
      if (current == selectedId) return true;
      final parent = widget.controller.folders
          .where((folder) => folder.id == current)
          .firstOrNull;
      current = parent?.parentId;
    }
    return false;
  }

  List<HomeProject> get _visibleProjects {
    final query = _search.text.trim().toLowerCase();
    final projects = widget.controller.projects.where((project) {
      if (_selectedFolderId != null &&
          !_inFolderTree(project.folderId, _selectedFolderId!)) {
        return false;
      }
      return query.isEmpty || project.name.toLowerCase().contains(query);
    }).toList();
    projects.sort((a, b) {
      final comparison = switch (_projectSort) {
        _ProjectSort.size => (a.width * a.height).compareTo(b.width * b.height),
        _ProjectSort.age => (a.modifiedAt ?? DateTime(1970)).compareTo(
          b.modifiedAt ?? DateTime(1970),
        ),
        _ProjectSort.name => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
      };
      final ordered = _sortAscending ? comparison : -comparison;
      return ordered != 0 ? ordered : a.id.compareTo(b.id);
    });
    return projects;
  }

  List<_LibrarySample> _samplesFor(_HomeSection section) => switch (section) {
    _HomeSection.templates => _templates,
    _HomeSection.components => _components,
    _HomeSection.projects => const [],
    _HomeSection.trash => const [],
  };

  void _activateRailSection(_HomeSection section) {
    setState(() {
      _openSection = section;
      _viewSection = section;
      _showAll = false;
      _selectedLibraryFolder = null;
      _selectedLibraryItem = null;
      _closeDrawer();
      _allFoldersVisible = false;
      if (section != _HomeSection.projects) _selectedFolderId = null;
    });
  }

  void _selectLibrary({String? folder, String? item}) {
    setState(() {
      _showAll = false;
      _selectedLibraryFolder = folder;
      _selectedLibraryItem = item;
      _closeDrawer();
    });
  }

  void _selectFolder(String? id, {bool toggle = true}) {
    setState(() {
      _showAll = false;
      _viewSection = _HomeSection.projects;
      _openSection = _HomeSection.projects;
      _selectedFolderId = toggle && _selectedFolderId == id ? null : id;
      _allFoldersVisible = false;
      _closeDrawer();
    });
  }

  void _selectAll() {
    setState(() {
      _showAll = true;
      _openSection = _HomeSection.projects;
      _viewSection = _HomeSection.projects;
      _selectedFolderId = null;
      _allFoldersVisible = false;
      _selectedLibraryFolder = null;
      _selectedLibraryItem = null;
      _closeDrawer();
    });
  }

  void _openPreset(_CanvasPreset preset) {
    final project = widget.controller.addProject(
      name: widget.controller.uniqueProjectName(preset.name),
      width: preset.width,
      height: preset.height,
      folderId: _selectedFolderId,
    );
    widget.onOpenProject(project);
  }

  void _createCustomProject(_ProjectDraft draft) {
    _createMenuController.close();
    final project = widget.controller.addProject(
      name: widget.controller.uniqueProjectName(draft.name),
      width: draft.width,
      height: draft.height,
      folderId: _selectedFolderId,
    );
    widget.onOpenProject(project);
  }

  void _createFolder({String? parentId}) {
    final folder = widget.controller.addFolder(
      'Nueva carpeta',
      parentId: parentId,
    );
    setState(() {
      if (parentId != null) _expanded.add(parentId);
      if (parentId == _selectedFolderId) _allFoldersVisible = true;
      _editingNameKey = 'tree-folder-${folder.id}';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_treeScroll.hasClients) return;
      final ids = <String>[];
      void visit(String? parent) {
        for (final candidate in widget.controller.folders.where(
          (f) => f.parentId == parent,
        )) {
          ids.add(candidate.id);
          if (_expanded.contains(candidate.id)) visit(candidate.id);
        }
        for (final project in widget.controller.projects.where(
          (p) => p.folderId == parent,
        )) {
          ids.add(project.id);
        }
      }

      visit(null);
      final top = 8.0 + ids.indexOf(folder.id) * 43;
      final bottom = top + 43;
      final position = _treeScroll.positions.last;
      final offset = position.pixels;
      final extent = position.viewportDimension;
      if (top < offset || bottom > offset + extent) {
        position.jumpTo(
          (top < offset ? top : bottom - extent).clamp(
            0.0,
            position.maxScrollExtent,
          ),
        );
      }
    });
  }

  void _startEditing(String key) => setState(() => _editingNameKey = key);

  Widget? _inlineName(
    String key,
    String name,
    ValueChanged<String> onSave, {
    double fontSize = 13,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    if (_editingNameKey != key) return null;
    return _InlineNameEditor(
      key: ValueKey('home-rename-$key'),
      initial: name,
      style: TextStyle(
        color: color ?? context.homeColors.textSecondary,
        fontSize: fontSize,
        fontWeight: fontWeight,
      ),
      onDone: (value) {
        if (!mounted || _editingNameKey != key) return;
        setState(() => _editingNameKey = null);
        if (value != null && value.trim().isNotEmpty && value.trim() != name) {
          onSave(value.trim());
        }
      },
    );
  }

  Future<void> _showHomeItemMenu({
    HomeFolder? folder,
    HomeProject? project,
    required String surface,
    required Offset position,
  }) async {
    if (folder == null && project == null) return;
    final action = await showEditorContextMenu<_HomeItemAction>(
      context: context,
      anchor: position,
      items: [
        _homeItemMenuRow(
          _HomeItemAction.open,
          folder == null ? 'Abrir proyecto' : 'Abrir carpeta',
          folder == null ? 'box' : 'folder',
        ),
        if (folder != null)
          _homeItemMenuRow(
            _HomeItemAction.newSubfolder,
            'Nueva subcarpeta',
            'folder-plus',
          ),
        _homeItemMenuRow(_HomeItemAction.rename, 'Cambiar nombre', 'pencil'),
        if (project != null)
          _homeItemMenuRow(
            _HomeItemAction.duplicate,
            'Duplicar proyecto',
            'copy',
          ),
        _homeItemMenuRow(_HomeItemAction.move, 'Mover a…', 'folder'),
        const EditorContextMenuDivider<_HomeItemAction>(),
        _homeItemMenuRow(_HomeItemAction.trash, 'Mover a la papelera', 'trash'),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _HomeItemAction.open:
        if (folder != null) {
          _selectFolder(folder.id, toggle: false);
        } else {
          widget.onOpenProject(project!);
        }
      case _HomeItemAction.newSubfolder:
        _createFolder(parentId: folder!.id);
      case _HomeItemAction.rename:
        if (folder != null) {
          _startEditing('$surface-folder-${folder.id}');
        } else {
          _startEditing('$surface-project-${project!.id}');
        }
      case _HomeItemAction.duplicate:
        widget.controller.duplicateProject(project!);
      case _HomeItemAction.move:
        await _showMoveMenu(
          folder: folder,
          project: project,
          position: position,
        );
      case _HomeItemAction.trash:
        final affectsCurrentFolder =
            folder != null &&
            widget.controller.isInFolder(_selectedFolderId, folder.id);
        final moved = folder != null
            ? widget.controller.trashFolder(folder)
            : widget.controller.trashProject(project!);
        if (moved && affectsCurrentFolder) {
          _selectAll();
        }
    }
  }

  Future<void> _showMoveMenu({
    HomeFolder? folder,
    HomeProject? project,
    required Offset position,
  }) async {
    const root = '__workspace_root__';
    final candidates = widget.controller.folders.where(
      (f) => folder == null || widget.controller.canMoveFolder(folder, f.id),
    );
    final destination = await showEditorContextMenu<String>(
      context: context,
      anchor: position,
      items: [
        EditorContextMenuItem(
          value: root,
          label: 'Todos los proyectos',
          icon: 'lucide-folder',
        ),
        for (final candidate in candidates)
          EditorContextMenuItem(
            value: candidate.id,
            label: _folderMenuLabel(candidate),
            icon: 'lucide-folder',
          ),
      ],
    );
    if (!mounted || destination == null) return;
    final id = destination == root ? null : destination;
    if (folder != null) {
      widget.controller.moveFolder(folder, id);
    } else {
      widget.controller.moveProject(project!, id);
    }
  }

  EditorMenuItem<_HomeItemAction> _homeItemMenuRow(
    _HomeItemAction action,
    String label,
    String icon,
  ) {
    return EditorContextMenuItem(
      key: ValueKey('home-item-${action.name}'),
      value: action,
      label: label,
      icon: 'lucide-$icon',
      destructive: action == _HomeItemAction.trash,
      submenu: action == _HomeItemAction.move,
    );
  }

  void _scrollRecents(double direction) {
    if (!_recentScroll.hasClients) return;
    final position = _recentScroll.position;
    final target = (_recentScroll.offset + direction * 260).clamp(
      0.0,
      position.maxScrollExtent,
    );
    _recentScroll.animateTo(
      target,
      duration: context.homeMotion(HomeMotion.drawer),
      curve: Curves.easeOutCubic,
    );
  }

  List<HomeFolder> get _folderPath {
    final result = <HomeFolder>[];
    var current = _selectedFolderId;
    while (current != null) {
      final folder = widget.controller.folders
          .where((candidate) => candidate.id == current)
          .firstOrNull;
      if (folder == null) break;
      result.insert(0, folder);
      current = folder.parentId;
    }
    return result;
  }

  Widget _buildTopNavigation(bool compact);
  Widget _lucide(String name, Color color, double size);
  Widget _buildLibraryContent(bool compact);
  Widget _createProjectButton(bool compact);
  Widget _buildRecentPanel(double width, bool compact);
  Widget _buildFolderPanel(double width, bool compact);
  Widget _buildProjectsPanel(
    List<HomeProject> projects,
    double width,
    double projectWidth,
  );
  Widget _menuRow(IconData icon, String label, {Widget? trailing});
  Widget _projectCatalogControls(HomeColors colors, bool compact);
  double _folderCardWidth(double available, int itemCount, bool compact);
  String _folderMenuLabel(HomeFolder folder);
}

class _EditorWorkspaceHomeState extends _HomePageStateBase
    with
        _HomeNavigation,
        _HomeSidebar,
        _HomeCreation,
        _HomeCollections,
        _HomeContent {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, child) => LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 720;
          if (!compact && (_drawerOpen || !_drawerAnimation.isDismissed)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _drawerAnimation.value = 0;
                if (_drawerOpen) setState(() => _drawerOpen = false);
              }
            });
          }
          return Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact)
                    SizedBox(width: 52, child: _buildActivityRail()),
                  if (!compact)
                    SizedBox(
                      width: _sidebarWidth,
                      child: _buildSidebar(compact: false),
                    ),
                  Expanded(child: _buildContent(compact)),
                ],
              ),
              if (compact)
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _drawerAnimation,
                    builder: (context, child) {
                      if (!_drawerOpen && _drawerAnimation.isDismissed) {
                        return const SizedBox.shrink();
                      }
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: IgnorePointer(
                              ignoring: !_drawerOpen,
                              child: FadeTransition(
                                opacity: _drawerAnimation,
                                child: GestureDetector(
                                  onTap: () => setState(_closeDrawer),
                                  child: const ColoredBox(
                                    color: Color(0x99000000),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: constraints.maxWidth * .82 > 290
                                ? 290
                                : constraints.maxWidth * .82,
                            child: IgnorePointer(
                              ignoring: !_drawerOpen,
                              child: ExcludeSemantics(
                                excluding: !_drawerOpen,
                                child: SlideTransition(
                                  position: _drawerSlide,
                                  child: Material(
                                    elevation: 18,
                                    color: context.homeColors.panel,
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 52,
                                          child: _buildActivityRail(),
                                        ),
                                        Expanded(
                                          child: _buildSidebar(compact: true),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
