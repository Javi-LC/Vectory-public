import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'design/ui_lab_design.dart';
import 'design/ui_lab_menu.dart';
import 'design/home_outline_icon.dart';

enum _HomeSection { projects, templates, components, trash }

enum _CreateMenuView { options, custom, presets, import }

enum _ProjectSort { size, age, name }

enum _SortChoice { size, age, name, ascending, descending }

enum _HomeItemAction { open, newSubfolder, rename, duplicate }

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

/// Demo-only Home data. Production projects will come from the document store.
class HomeProject {
  const HomeProject({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    this.folderId,
    this.lastEditedLabel = 'hace un momento',
    this.createdLabel = 'hoy',
  });

  final String id;
  final String name;
  final int width;
  final int height;
  final String? folderId;
  final String lastEditedLabel;
  final String createdLabel;
}

class HomeFolder {
  const HomeFolder({
    required this.id,
    required this.name,
    this.parentId,
    this.createdLabel = 'hoy',
  });

  final String id;
  final String name;
  final String? parentId;
  final String createdLabel;
}

class HomeLabController extends ChangeNotifier {
  final List<HomeFolder> folders = [
    const HomeFolder(id: 'brand', name: 'Marca', createdLabel: 'hace 3 meses'),
    const HomeFolder(
      id: 'social',
      name: 'Redes sociales',
      createdLabel: 'hace 2 meses',
    ),
    const HomeFolder(
      id: 'campaign',
      name: 'Campaña',
      parentId: 'social',
      createdLabel: 'hace 1 mes',
    ),
  ];

  final List<HomeProject> projects = [
    const HomeProject(
      id: 'landing',
      name: 'Landing page',
      width: 1920,
      height: 1080,
      folderId: 'brand',
      lastEditedLabel: 'hace 2 h',
      createdLabel: 'hace 3 meses',
    ),
    const HomeProject(
      id: 'brand-board',
      name: 'Brand board',
      width: 1440,
      height: 900,
      folderId: 'brand',
      lastEditedLabel: 'ayer',
      createdLabel: 'hace 3 meses',
    ),
    const HomeProject(
      id: 'social-post',
      name: 'Social post',
      width: 1080,
      height: 1080,
      folderId: 'social',
      lastEditedLabel: 'hace 3 días',
      createdLabel: 'hace 2 meses',
    ),
    const HomeProject(
      id: 'campaign-cover',
      name: 'Campaign cover',
      width: 1920,
      height: 1080,
      folderId: 'campaign',
      lastEditedLabel: 'hace 1 semana',
      createdLabel: 'hace 1 mes',
    ),
    const HomeProject(
      id: 'app-icon',
      name: 'App icon',
      width: 1024,
      height: 1024,
      folderId: 'brand',
      lastEditedLabel: 'hace 2 semanas',
      createdLabel: 'hace 2 meses',
    ),
    const HomeProject(
      id: 'story-ad',
      name: 'Story ad',
      width: 1080,
      height: 1920,
      folderId: 'social',
      lastEditedLabel: 'hace 1 mes',
      createdLabel: 'hace 2 meses',
    ),
  ];

  int _nextId = 1;

  HomeProject addProject({
    required String name,
    required int width,
    required int height,
    String? folderId,
  }) {
    final project = HomeProject(
      id: 'new-${_nextId++}',
      name: name,
      width: width,
      height: height,
      folderId: folderId,
    );
    projects.insert(0, project);
    notifyListeners();
    return project;
  }

  HomeFolder addFolder(String name, {String? parentId}) {
    final folder = HomeFolder(
      id: 'folder-${_nextId++}',
      name: name,
      parentId: parentId,
    );
    folders.add(folder);
    notifyListeners();
    return folder;
  }

  void renameFolder(HomeFolder folder, String name) {
    final index = folders.indexWhere((item) => item.id == folder.id);
    if (index < 0) return;
    folders[index] = HomeFolder(
      id: folder.id,
      name: name,
      parentId: folder.parentId,
      createdLabel: folder.createdLabel,
    );
    notifyListeners();
  }

  void renameProject(HomeProject project, String name) {
    final index = projects.indexWhere((item) => item.id == project.id);
    if (index < 0) return;
    projects[index] = HomeProject(
      id: project.id,
      name: name,
      width: project.width,
      height: project.height,
      folderId: project.folderId,
      lastEditedLabel: project.lastEditedLabel,
      createdLabel: project.createdLabel,
    );
    notifyListeners();
  }

  String uniqueProjectName(String base) {
    var candidate = base;
    var suffix = 2;
    while (projects.any(
      (project) => project.name.toLowerCase() == candidate.toLowerCase(),
    )) {
      candidate = '$base $suffix';
      suffix++;
    }
    return candidate;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onOpenProject,
    this.onOpenSettings,
  });

  final HomeLabController controller;
  final ValueChanged<HomeProject> onOpenProject;
  final VoidCallback? onOpenSettings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  static const _sidebarWidth = 276.0;
  static const _trashSamples = [
    HomeProject(
      id: 'trash-draft',
      name: 'Boceto antiguo',
      width: 1920,
      height: 1080,
      folderId: 'brand',
    ),
    HomeProject(
      id: 'trash-concept',
      name: 'Concepto descartado',
      width: 1080,
      height: 1080,
      folderId: 'social',
    ),
  ];
  static const _templates = [
    _LibrarySample(
      'editorial',
      'Portada editorial',
      'Diseño',
      'Base para una portada adaptable.',
    ),
    _LibrarySample(
      'presentation',
      'Presentación limpia',
      'Diseño',
      'Diapositivas con jerarquía clara.',
    ),
    _LibrarySample(
      'social-kit',
      'Kit para redes',
      'Marketing',
      'Piezas sociales listas para adaptar.',
    ),
  ];
  static const _components = [
    _LibrarySample(
      'button',
      'Botón principal',
      'Interfaz',
      'Grupo reutilizable de botón y estados.',
    ),
    _LibrarySample(
      'product-card',
      'Tarjeta de producto',
      'Interfaz',
      'Imagen, texto y acción en un grupo.',
    ),
    _LibrarySample(
      'badge',
      'Etiqueta',
      'Elementos',
      'Etiqueta editable y reutilizable.',
    ),
  ];
  static const _presets = [
    _CanvasPreset('Presentación', 1920, 1080, Icons.desktop_windows_rounded),
    _CanvasPreset('Publicación', 1080, 1080, Icons.crop_square_rounded),
    _CanvasPreset('Historia', 1080, 1920, Icons.smartphone_rounded),
  ];

  final ScrollController _recentScroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  final MenuController _createMenuController = MenuController();
  late final AnimationController _drawerAnimation;
  late final Animation<Offset> _drawerSlide;
  final GlobalKey _folderFilterAnchor = GlobalKey();
  final Set<String> _expanded = {'brand', 'social'};
  final Set<String> _expandedLibraryFolders = {
    'templates-Diseño',
    'components-Interfaz',
  };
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
    _drawerAnimation = AnimationController(
      vsync: this,
      duration: UiLabMotionTiming.drawer,
      reverseDuration: UiLabMotionTiming.panel,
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
        _ProjectSort.age =>
          widget.controller.projects
              .indexOf(b)
              .compareTo(widget.controller.projects.indexOf(a)),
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

  List<_LibrarySample> get _visibleLibrarySamples {
    final query = _search.text.trim().toLowerCase();
    return _samplesFor(_viewSection).where((sample) {
      if (_selectedLibraryFolder != null &&
          sample.folder != _selectedLibraryFolder) {
        return false;
      }
      if (_selectedLibraryItem != null && sample.id != _selectedLibraryItem) {
        return false;
      }
      return query.isEmpty || sample.name.toLowerCase().contains(query);
    }).toList();
  }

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
        color: color ?? context.uiColors.textSecondary,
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
    final action = await showUiLabFadeMenu<_HomeItemAction>(
      context: context,
      anchor: position,
      constraints: const BoxConstraints(minWidth: 226, maxWidth: 268),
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
        widget.controller.addProject(
          name: widget.controller.uniqueProjectName('${project!.name} copia'),
          width: project.width,
          height: project.height,
          folderId: project.folderId,
        );
    }
  }

  PopupMenuItem<_HomeItemAction> _homeItemMenuRow(
    _HomeItemAction action,
    String label,
    String icon,
  ) {
    final colors = context.uiColors;
    return PopupMenuItem(
      key: ValueKey('home-item-${action.name}'),
      value: action,
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Row(
        children: [
          _lucide(icon, colors.textSecondary, 18),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textPrimary, fontSize: 12),
            ),
          ),
        ],
      ),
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
      duration: context.uiMotion(UiLabMotionTiming.drawer),
      curve: Curves.easeOutCubic,
    );
  }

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
                                    color: context.uiColors.panel,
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

  Widget _buildTopNavigation(bool compact) {
    final colors = context.uiColors;
    final trail = <(String, VoidCallback)>[];
    if (!_showAll) {
      final section = _viewSection;
      if (section == _HomeSection.projects) {
        for (final folder in _folderPath) {
          trail.add((
            folder.name,
            () => _selectFolder(folder.id, toggle: false),
          ));
        }
      } else {
        trail.add((
          section.title,
          () => setState(() {
            _selectedLibraryFolder = null;
            _selectedLibraryItem = null;
          }),
        ));
        if (section != _HomeSection.trash && _selectedLibraryFolder != null) {
          trail.add((
            _selectedLibraryFolder!,
            () => _selectLibrary(folder: _selectedLibraryFolder),
          ));
        }
      }
    }
    final projectMode = _showAll || _viewSection == _HomeSection.projects;
    Widget bar(Widget child) => Container(
      key: const ValueKey('home-explorer-bar'),
      width: double.infinity,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - 14;
        final stacked = available < (projectMode ? 900 : 430);
        final controls = projectMode
            ? _projectCatalogControls(colors, compact || available < 760)
            : null;
        final search = _buildExplorerSearch(compact);
        final location = _buildExplorerLocation(trail);
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar(location),
              const SizedBox(height: 9),
              Padding(
                padding: const EdgeInsets.only(left: 7),
                child: Row(
                  children: [
                    if (controls != null) ...[
                      controls,
                      const SizedBox(width: 8),
                    ],
                    Expanded(child: search),
                  ],
                ),
              ),
            ],
          );
        }
        final searchWidth = (available * .32).clamp(170.0, 250.0);
        return bar(
          Row(
            children: [
              Expanded(child: location),
              if (controls != null) ...[const SizedBox(width: 12), controls],
              const SizedBox(width: 12),
              SizedBox(width: searchWidth, child: search),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExplorerLocation(List<(String, VoidCallback)> trail) {
    final colors = context.uiColors;
    final collapsed = trail.length > 2;
    final visible = collapsed ? [trail.first, trail.last] : trail;
    return SizedBox(
      key: const ValueKey('home-location'),
      height: 42,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const SizedBox(width: 16),
            TextButton(
              key: const ValueKey('home-nav-home'),
              onPressed: _selectAll,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KeyedSubtree(
                    key: const ValueKey('home-breadcrumb-house'),
                    child: _lucide('house', colors.textPrimary, 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Todos los proyectos',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            for (var index = 0; index < visible.length; index++) ...[
              const SizedBox(width: 9),
              Text('›', style: TextStyle(color: colors.textSecondary)),
              const SizedBox(width: 9),
              if (collapsed && index == 1) ...[
                Text('…', style: TextStyle(color: colors.textSecondary)),
                const SizedBox(width: 9),
                Text('›', style: TextStyle(color: colors.textSecondary)),
                const SizedBox(width: 9),
              ],
              TextButton(
                onPressed: visible[index].$2,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  visible[index].$1,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExplorerSearch(bool compact) {
    final colors = context.uiColors;
    return SizedBox(
      height: 42,
      child: TextField(
        key: const ValueKey('home-search'),
        controller: _search,
        textAlignVertical: TextAlignVertical.center,
        onChanged: (_) => setState(() {}),
        style: TextStyle(color: colors.textPrimary, fontSize: 12),
        decoration: InputDecoration(
          hintText: compact
              ? 'Buscar'
              : _viewSection == _HomeSection.trash && !_showAll
              ? 'Buscar en Papelera'
              : 'Buscar en Proyectos...',
          hintStyle: TextStyle(color: colors.textSecondary),
          suffixIcon: Center(
            widthFactor: 1,
            child: _lucide('search', colors.textSecondary, 18),
          ),
          suffixIconConstraints: const BoxConstraints.tightFor(
            width: 42,
            height: 42,
          ),
          filled: true,
          fillColor: colors.floating,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 13),
          constraints: const BoxConstraints.tightFor(height: 42),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _lucide(String name, Color color, double size) => SvgPicture.asset(
    'assets/icons/lucide-$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );

  Widget _buildActivityRail() {
    final colors = context.uiColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          right: BorderSide(color: colors.menuBorder.withValues(alpha: .55)),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          for (final section in _HomeSection.values.where(
            (section) => section != _HomeSection.trash,
          ))
            _activityButton(
              id: 'home-rail-${section.name}',
              tooltip: section.title,
              kind: switch (section) {
                _HomeSection.projects => HomeOutlineKind.project,
                _HomeSection.templates => HomeOutlineKind.template,
                _HomeSection.components => HomeOutlineKind.component,
                _HomeSection.trash => null,
              },
              selected: _openSection == section,
              onTap: () => _activateRailSection(section),
            ),
          const Spacer(),
          _activityButton(
            id: 'home-rail-trash',
            tooltip: 'Papelera',
            iconAsset: 'assets/icons/lucide-trash.svg',
            selected: _openSection == _HomeSection.trash,
            onTap: () => _activateRailSection(_HomeSection.trash),
          ),
          _activityButton(
            id: 'home-rail-settings',
            tooltip: 'Ajustes',
            selected: false,
            onTap: widget.onOpenSettings,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _activityButton({
    required String id,
    required String tooltip,
    required bool selected,
    required VoidCallback? onTap,
    HomeOutlineKind? kind,
    String? iconAsset,
  }) {
    final colors = context.uiColors;
    final iconColor = selected ? colors.textPrimary : colors.textSecondary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey(id),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 49,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 7,
                  bottom: 7,
                  child: AnimatedOpacity(
                    duration: context.uiQuickMotion,
                    opacity: selected ? 1 : 0,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: kind == null
                      ? SvgPicture.asset(
                          iconAsset ?? 'assets/icons/lucide-settings.svg',
                          width: 24,
                          height: 24,
                          colorFilter: ColorFilter.mode(
                            iconColor,
                            BlendMode.srcIn,
                          ),
                        )
                      : HomeOutlineIcon(kind: kind, size: 24, color: iconColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSidebar({required bool compact}) {
    final colors = context.uiColors;
    return Container(
      key: const ValueKey('home-sidebar'),
      decoration: BoxDecoration(
        color: colors.panel,
        border: const Border(right: BorderSide(color: Color(0xff303034))),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              _openSection,
              showCloseButton: compact && _drawerOpen,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: context.uiMotion(UiLabMotionTiming.content),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: KeyedSubtree(
                  key: ValueKey(_openSection),
                  child: switch (_openSection) {
                    _HomeSection.projects => _buildProjectsTree(),
                    _HomeSection.trash => _buildTrashTree(),
                    _ => _buildLibraryTree(_openSection),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(_HomeSection section, {required bool showCloseButton}) {
    final colors = context.uiColors;
    return Container(
      key: ValueKey('home-section-${section.name}'),
      height: 44,
      padding: const EdgeInsets.only(left: 17, right: 6),
      alignment: Alignment.centerLeft,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xff303034))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              section.title,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (showCloseButton)
            IconButton(
              key: const ValueKey('home-close-tree'),
              tooltip: 'Cerrar navegación',
              onPressed: () => setState(_closeDrawer),
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              padding: EdgeInsets.zero,
              icon: _lucide('panel-left-close', colors.textSecondary, 20),
            ),
        ],
      ),
    );
  }

  Widget _buildProjectsTree() {
    final colors = context.uiColors;
    final treeRows = <Widget>[
      for (final folder in widget.controller.folders.where(
        (folder) => folder.parentId == null,
      ))
        ..._folderRows(folder, 0),
      for (final project in widget.controller.projects.where(
        (project) => project.folderId == null,
      ))
        _navRow(
          id: 'home-tree-project-${project.id}',
          label: project.name,
          outlineIcon: HomeOutlineKind.project,
          selected: false,
          onTap: () => widget.onOpenProject(project),
          onDoubleTap: () => _startEditing('tree-project-${project.id}'),
          labelWidget: _inlineName(
            'tree-project-${project.id}',
            project.name,
            (name) => widget.controller.renameProject(project, name),
          ),
          onContextMenu: (position) => _showHomeItemMenu(
            project: project,
            surface: 'tree',
            position: position,
          ),
        ),
    ];
    final createFolderRow = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _navRow(
        id: 'home-new-folder',
        label: 'Crear carpeta',
        lucideIcon: 'plus',
        selected: false,
        onTap: () => _createFolder(),
      ),
    );
    return Column(
      children: [
        const SizedBox(height: 9),
        _navRow(
          id: 'home-all-projects',
          label: 'Todos los proyectos',
          lucideIcon: 'layout-dashboard',
          selected: _selectedFolderId == null,
          onTap: () => _selectFolder(null, toggle: false),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Each navigation row is 39px high with 2px padding on both sides.
              final contentHeight = 8 + treeRows.length * 43 + 51;
              final pinCreate = contentHeight > constraints.maxHeight;
              final tree = ListView(
                key: const ValueKey('home-project-tree-scroll'),
                padding: EdgeInsets.only(top: 8, bottom: pinCreate ? 32 : 0),
                children: [...treeRows, if (!pinCreate) createFolderRow],
              );
              if (!pinCreate) return tree;
              return Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: tree),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Container(
                              key: const ValueKey('home-project-tree-fade'),
                              height: 30,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    colors.panel.withValues(alpha: 0),
                                    colors.panel,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ColoredBox(color: colors.panel, child: createFolderRow),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTrashTree() {
    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      children: [
        for (final project in _trashSamples)
          _navRow(
            id: 'home-trash-tree-${project.id}',
            label: project.name,
            outlineIcon: HomeOutlineKind.project,
            selected: false,
            onTap: null,
          ),
      ],
    );
  }

  Widget _buildLibraryTree(_HomeSection section) {
    final samples = _samplesFor(section);
    final folders = samples.map((sample) => sample.folder).toSet();
    final kind = section == _HomeSection.templates
        ? HomeOutlineKind.template
        : HomeOutlineKind.component;
    return Column(
      children: [
        const SizedBox(height: 9),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            children: [
              for (final folder in folders) ...[
                _navRow(
                  id: 'home-${section.name}-folder-$folder',
                  label: folder,
                  outlineIcon: HomeOutlineKind.folder,
                  selected:
                      _selectedLibraryFolder == folder &&
                      _selectedLibraryItem == null,
                  trailing: IconButton(
                    tooltip:
                        _expandedLibraryFolders.contains(
                          '${section.name}-$folder',
                        )
                        ? 'Contraer'
                        : 'Expandir',
                    icon: Icon(
                      _expandedLibraryFolders.contains(
                            '${section.name}-$folder',
                          )
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_right_rounded,
                      size: 18,
                    ),
                    onPressed: () => setState(() {
                      final id = '${section.name}-$folder';
                      if (!_expandedLibraryFolders.add(id)) {
                        _expandedLibraryFolders.remove(id);
                      }
                    }),
                  ),
                  onTap: () => _selectLibrary(folder: folder),
                ),
                if (_expandedLibraryFolders.contains('${section.name}-$folder'))
                  for (final sample in samples.where(
                    (sample) => sample.folder == folder,
                  ))
                    _navRow(
                      id: 'home-${section.name}-item-${sample.id}',
                      label: sample.name,
                      outlineIcon: kind,
                      selected: _selectedLibraryItem == sample.id,
                      depth: 1,
                      onTap: () => _selectLibrary(item: sample.id),
                    ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _folderRows(HomeFolder folder, int depth) {
    final children = widget.controller.folders
        .where((child) => child.parentId == folder.id)
        .toList();
    final projects = widget.controller.projects
        .where((project) => project.folderId == folder.id)
        .toList();
    return [
      _navRow(
        id: 'home-folder-${folder.id}',
        label: folder.name,
        outlineIcon: HomeOutlineKind.folder,
        selected: _selectedFolderId == folder.id,
        depth: depth,
        trailing: IconButton(
          tooltip: _expanded.contains(folder.id) ? 'Contraer' : 'Expandir',
          icon: Icon(
            _expanded.contains(folder.id)
                ? Icons.keyboard_arrow_down_rounded
                : Icons.keyboard_arrow_right_rounded,
            size: 18,
          ),
          onPressed: () => setState(() {
            if (!_expanded.add(folder.id)) _expanded.remove(folder.id);
          }),
        ),
        onTap: () => _selectFolder(folder.id),
        onDoubleTap: () => _startEditing('tree-folder-${folder.id}'),
        labelWidget: _inlineName(
          'tree-folder-${folder.id}',
          folder.name,
          (name) => widget.controller.renameFolder(folder, name),
          color: _selectedFolderId == folder.id
              ? context.uiColors.textPrimary
              : context.uiColors.textSecondary,
          fontWeight: _selectedFolderId == folder.id
              ? FontWeight.w600
              : FontWeight.w500,
        ),
        onContextMenu: (position) => _showHomeItemMenu(
          folder: folder,
          surface: 'tree',
          position: position,
        ),
      ),
      if (_expanded.contains(folder.id)) ...[
        for (final child in children) ..._folderRows(child, depth + 1),
        for (final project in projects)
          _navRow(
            id: 'home-tree-project-${project.id}',
            label: project.name,
            outlineIcon: HomeOutlineKind.project,
            selected: false,
            depth: depth + 1,
            onTap: () => widget.onOpenProject(project),
            onDoubleTap: () => _startEditing('tree-project-${project.id}'),
            labelWidget: _inlineName(
              'tree-project-${project.id}',
              project.name,
              (name) => widget.controller.renameProject(project, name),
            ),
            onContextMenu: (position) => _showHomeItemMenu(
              project: project,
              surface: 'tree',
              position: position,
            ),
          ),
      ],
    ];
  }

  Widget _navRow({
    required String id,
    required String label,
    IconData? icon,
    HomeOutlineKind? outlineIcon,
    String? lucideIcon,
    required bool selected,
    required VoidCallback? onTap,
    VoidCallback? onDoubleTap,
    Widget? labelWidget,
    ValueChanged<Offset>? onContextMenu,
    int depth = 0,
    Widget? trailing,
  }) {
    final colors = context.uiColors;
    return Padding(
      padding: EdgeInsets.fromLTRB(12 + depth * 14.0, 2, 12, 2),
      child: GestureDetector(
        onSecondaryTapDown: onContextMenu == null
            ? null
            : (details) => onContextMenu(details.globalPosition),
        onLongPressStart: onContextMenu == null
            ? null
            : (details) => onContextMenu(details.globalPosition),
        child: AnimatedContainer(
          duration: context.uiQuickMotion,
          curve: UiLabMotionTiming.enter,
          decoration: BoxDecoration(
            color: selected ? colors.hover : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              key: ValueKey(id),
              borderRadius: BorderRadius.circular(9),
              onTap: onTap,
              child: SizedBox(
                height: 39,
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    if (outlineIcon != null)
                      HomeOutlineIcon(
                        kind: outlineIcon,
                        size: 20,
                        color: selected
                            ? colors.textPrimary
                            : colors.textSecondary,
                      )
                    else if (lucideIcon != null)
                      _lucide(
                        lucideIcon,
                        selected ? colors.textPrimary : colors.textSecondary,
                        20,
                      )
                    else
                      Icon(
                        icon,
                        size: 18,
                        color: selected
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    const SizedBox(width: 11),
                    Expanded(
                      child:
                          labelWidget ??
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _RenameableName(
                              onActivate: onTap,
                              onRename: onDoubleTap,
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.fade,
                                softWrap: false,
                                style: TextStyle(
                                  color: selected
                                      ? colors.textPrimary
                                      : colors.textSecondary,
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrashContent(bool compact) {
    final colors = context.uiColors;
    final query = _search.text.trim().toLowerCase();
    final deleted = _trashSamples
        .where(
          (project) =>
              query.isEmpty || project.name.toLowerCase().contains(query),
        )
        .toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = compact ? 18.0 : 42.0;
        final contentWidth = constraints.maxWidth - inset * 2;
        final columns = contentWidth >= 690
            ? 3
            : contentWidth >= 440
            ? 2
            : 1;
        final cardWidth = (contentWidth - (columns - 1) * 16) / columns;
        return ColoredBox(
          color: colors.canvas,
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset, compact ? 23 : 44, inset, 35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (compact) ...[
                        IconButton(
                          key: const ValueKey('home-open-tree'),
                          tooltip: 'Abrir navegación',
                          onPressed: _openDrawer,
                          icon: _lucide(
                            'panel-left-open',
                            colors.textSecondary,
                            21,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          'Papelera',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: compact ? 21 : 27,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Vista previa de los proyectos eliminados.',
                    style: TextStyle(color: colors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  _buildTopNavigation(compact),
                  const SizedBox(height: 28),
                  Text(
                    'PROYECTOS · ${deleted.length}',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (deleted.isEmpty)
                    Container(
                      key: const ValueKey('home-trash-empty'),
                      width: contentWidth,
                      padding: const EdgeInsets.symmetric(vertical: 44),
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border.all(color: colors.menuBorder),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          SvgPicture.asset(
                            'assets/icons/lucide-trash.svg',
                            width: 26,
                            height: 26,
                            colorFilter: ColorFilter.mode(
                              colors.textSecondary,
                              BlendMode.srcIn,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            query.isEmpty
                                ? 'La Papelera está vacía.'
                                : 'No hay proyectos que coincidan.',
                            style: TextStyle(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    )
                  else
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final project in deleted)
                          Container(
                            key: ValueKey('home-trash-project-${project.id}'),
                            width: cardWidth,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: colors.panel,
                              border: Border.all(color: colors.menuBorder),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                HomeOutlineIcon(
                                  kind: HomeOutlineKind.project,
                                  size: 24,
                                  color: colors.textSecondary,
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  project.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${project.width} × ${project.height} px',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  key: ValueKey(
                                    'home-restore-preview-${project.id}',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: colors.menuBorder,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Restaurar',
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(bool compact) {
    if (!_showAll && _viewSection == _HomeSection.trash) {
      return _buildTrashContent(compact);
    }
    if (!_showAll && _viewSection != _HomeSection.projects) {
      return _buildLibraryContent(compact);
    }
    final colors = context.uiColors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = compact ? 18.0 : 42.0;
        final contentWidth = constraints.maxWidth - inset * 2;
        final projects = _visibleProjects;
        final projectCardWidth = _projectCardWidth(
          contentWidth,
          projects.length,
        );
        return ColoredBox(
          color: colors.canvas,
          child: SingleChildScrollView(
            key: ValueKey(
              _showAll
                  ? 'home-workspace-scroll'
                  : 'home-folder-scroll-${_selectedFolderId ?? 'all'}',
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset, compact ? 23 : 44, inset, 35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (compact) ...[
                        IconButton(
                          key: const ValueKey('home-open-tree'),
                          tooltip: 'Proyectos y carpetas',
                          onPressed: _openDrawer,
                          icon: _lucide(
                            'panel-left-open',
                            colors.textSecondary,
                            21,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          'Espacio de trabajo',
                          overflow: TextOverflow.ellipsis,
                          key: const ValueKey('home-page-title'),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: compact ? 21 : 27,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _createProjectButton(compact),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _buildRecentPanel(contentWidth, compact),
                  const SizedBox(height: 26),
                  Divider(color: colors.menuBorder, height: 1),
                  const SizedBox(height: 20),
                  _buildTopNavigation(compact),
                  const SizedBox(height: 22),
                  _buildFolderPanel(contentWidth, compact),
                  const SizedBox(height: 26),
                  _buildProjectsPanel(projects, contentWidth, projectCardWidth),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  double _projectCardWidth(double available, int itemCount) {
    const gap = 16.0;
    final target = available >= 700 ? 285.0 : 250.0;
    final columns = available < 320 || itemCount < 2
        ? 1
        : ((available + gap) / (target + gap)).ceil().clamp(2, itemCount);
    final filledWidth = (available - (columns - 1) * gap) / columns;
    return filledWidth.clamp(0.0, 285.0);
  }

  double _folderCardWidth(double available, int itemCount, bool compact) {
    const gap = 16.0;
    if (itemCount < 2) return available.clamp(0.0, 322.0);
    final minWidth = compact ? 280.0 : 270.0;
    final columns = ((available + gap) / (minWidth + gap)).floor().clamp(
      1,
      itemCount,
    );
    final filledWidth = (available - (columns - 1) * gap) / columns;
    return filledWidth.clamp(0.0, compact ? 560.0 : 322.0);
  }

  Widget _createProjectButton(bool compact) {
    final colors = context.uiColors;
    return MenuAnchor(
      controller: _createMenuController,
      alignmentOffset: const Offset(0, 7),
      animated: false,
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      ),
      onOpen: () => setState(() {
        _createProjectMenuOpen = true;
        _createMenuView = _CreateMenuView.options;
      }),
      onClose: () => setState(() {
        _createProjectMenuOpen = false;
        _createMenuView = _CreateMenuView.options;
      }),
      menuChildren: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: context.uiMotion(UiLabMotionTiming.menu),
          curve: UiLabMotionTiming.menuFade,
          builder: (context, opacity, child) =>
              Opacity(opacity: opacity, child: child),
          child: Material(
            color: colors.menu,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: colors.menuBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                key: const ValueKey('home-create-menu-content'),
                width: _createMenuView == _CreateMenuView.options ? 252 : 296,
                child: AnimatedSize(
                  duration: context.uiQuickMotion,
                  alignment: Alignment.topCenter,
                  curve: Curves.easeInOutCubic,
                  child: _createMenuContent(colors),
                ),
              ),
            ),
          ),
        ),
      ],
      builder: (context, controller, child) => InkWell(
        key: const ValueKey('home-create-project'),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        borderRadius: BorderRadius.circular(10),
        child: MouseRegion(
          onEnter: (_) => setState(() => _createProjectHovered = true),
          onExit: (_) => setState(() => _createProjectHovered = false),
          child: AnimatedContainer(
            key: const ValueKey('home-create-project-face'),
            duration: context.uiQuickMotion,
            curve: Curves.easeOutCubic,
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Color.lerp(
                colors.accent,
                colors.onAccent,
                _createProjectHovered || _createProjectMenuOpen ? .10 : 0,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _lucide('plus', colors.onAccent, 17),
                const SizedBox(width: 8),
                Text(
                  compact ? 'Crear' : 'Crear proyecto',
                  style: TextStyle(
                    color: colors.onAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 9),
                _lucide('chevron-down', colors.onAccent, 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _createMenuContent(UiLabColors colors) {
    switch (_createMenuView) {
      case _CreateMenuView.options:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _createMenuOption(
              'home-create-custom',
              Icons.add_rounded,
              'Crear nuevo',
              () => setState(() => _createMenuView = _CreateMenuView.custom),
            ),
            _createMenuOption(
              'home-create-preset',
              Icons.dashboard_customize_outlined,
              'Crear desde preset',
              () => setState(() => _createMenuView = _CreateMenuView.presets),
            ),
            _createMenuOption(
              'home-import-project',
              Icons.file_upload_outlined,
              'Importar proyecto',
              () => setState(() => _createMenuView = _CreateMenuView.import),
            ),
          ],
        );
      case _CreateMenuView.custom:
        return _CreateProjectForm(
          onBack: () =>
              setState(() => _createMenuView = _CreateMenuView.options),
          onCreate: _createCustomProject,
        );
      case _CreateMenuView.presets:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _createMenuBack('Crear desde preset', colors),
            for (final preset in _presets)
              _createMenuOption(
                'home-preset-${preset.name}',
                preset.icon,
                preset.name,
                () {
                  _createMenuController.close();
                  _openPreset(preset);
                },
                detail: '${preset.width} × ${preset.height} px',
              ),
          ],
        );
      case _CreateMenuView.import:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _createMenuBack('Importar proyecto', colors),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
              child: Text(
                'La importación llegará más adelante al prototipo.',
                style: TextStyle(color: colors.textSecondary, fontSize: 12),
              ),
            ),
          ],
        );
    }
  }

  Widget _createMenuBack(String label, UiLabColors colors) => InkWell(
    key: const ValueKey('home-create-back'),
    onTap: () => setState(() => _createMenuView = _CreateMenuView.options),
    borderRadius: BorderRadius.circular(8),
    child: SizedBox(
      height: 40,
      child: Row(
        children: [
          const SizedBox(width: 11),
          _lucide('arrow-left', colors.textSecondary, 16),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _createMenuOption(
    String key,
    IconData icon,
    String label,
    VoidCallback onTap, {
    String? detail,
  }) => InkWell(
    key: ValueKey(key),
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: SizedBox(
      height: 46,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: _menuRow(
          icon,
          label,
          trailing: detail == null
              ? _lucide('chevron-right', context.uiColors.textSecondary, 14)
              : Text(
                  detail,
                  style: TextStyle(
                    color: context.uiColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
        ),
      ),
    ),
  );

  Widget _menuRow(IconData icon, String label, {Widget? trailing}) {
    final colors = context.uiColors;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.textSecondary),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: colors.textPrimary, fontSize: 12),
          ),
        ),
        ?trailing,
      ],
    );
  }

  Widget _buildRecentPanel(double width, bool compact) {
    final colors = context.uiColors;
    final recent = widget.controller.projects.take(6).toList();
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Proyectos recientes',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!compact) ...[
                IconButton(
                  key: const ValueKey('home-recent-prev'),
                  tooltip: 'Ver anteriores',
                  onPressed: () => _scrollRecents(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                IconButton(
                  key: const ValueKey('home-recent-next'),
                  tooltip: 'Ver más recientes',
                  onPressed: () => _scrollRecents(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 198,
            child: RepaintBoundary(
              key: const ValueKey('home-recent-viewport'),
              child: ClipRect(
                clipper: const _RecentEdgeClipper(),
                child: ShaderMask(
                  key: const ValueKey('home-recent-edge-fade'),
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) {
                    final fadeStart = (bounds.width - 46).clamp(
                      0.0,
                      bounds.width,
                    );
                    final fadeEnd = (bounds.width - 8).clamp(0.0, bounds.width);
                    return LinearGradient(
                      colors: const [
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                        Colors.transparent,
                      ],
                      stops: [
                        0,
                        fadeStart / bounds.width,
                        fadeEnd / bounds.width,
                        1,
                      ],
                    ).createShader(bounds);
                  },
                  child: ScrollConfiguration(
                    behavior: const _HomeDragScrollBehavior(),
                    child: ListView.separated(
                      key: const ValueKey('home-recent-list'),
                      controller: _recentScroll,
                      scrollDirection: Axis.horizontal,
                      addRepaintBoundaries: false,
                      itemCount: recent.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 16),
                      itemBuilder: (context, index) => _ProjectCard(
                        project: recent[index],
                        width: 240,
                        keyPrefix: 'home-recent-project',
                        onTap: () => widget.onOpenProject(recent[index]),
                        onDoubleTap: () =>
                            _startEditing('recent-project-${recent[index].id}'),
                        nameEditor: _inlineName(
                          'recent-project-${recent[index].id}',
                          recent[index].name,
                          (name) => widget.controller.renameProject(
                            recent[index],
                            name,
                          ),
                          fontSize: 12,
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        onContextMenu: (position) => _showHomeItemMenu(
                          project: recent[index],
                          surface: 'recent',
                          position: position,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFolderPanel(double width, bool compact) {
    final folders = widget.controller.folders
        .where((folder) => folder.parentId == _selectedFolderId)
        .toList();
    final colors = context.uiColors;
    final cardWidth = _folderCardWidth(width, folders.length, compact);
    final firstRowCount = folders.isEmpty
        ? 0
        : _listMode
        ? 1
        : ((width + 16) / (cardWidth + 16)).floor().clamp(1, folders.length);
    final compactRows = firstRowCount == 0
        ? 0
        : ((3 + firstRowCount - 1) ~/ firstRowCount) * firstRowCount;
    final collapsedCount = compact ? compactRows : firstRowCount;
    final visibleFolders = _allFoldersVisible
        ? folders
        : folders.take(collapsedCount).toList();
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _collectionHeading(
                    'Carpetas',
                    folders.length,
                    'folder',
                    _foldersExpanded,
                    () => setState(() => _foldersExpanded = !_foldersExpanded),
                  ),
                ),
              ),
              if (_foldersExpanded && folders.length > collapsedCount)
                _folderMoreButton(colors),
            ],
          ),
          if (_foldersExpanded) ...[
            const SizedBox(height: 14),
            if (folders.isEmpty)
              Text(
                'No hay carpetas aquí.',
                style: TextStyle(color: colors.textSecondary, fontSize: 12),
              )
            else if (_listMode)
              AnimatedSize(
                duration: context.uiMotion(UiLabMotionTiming.panel),
                curve: Curves.easeInOutCubic,
                alignment: Alignment.topLeft,
                child: _homeListTable('folders', width, [
                  for (final folder in visibleFolders)
                    _HomeListRow(
                      id: 'home-list-folder-${folder.id}',
                      name: folder.name,
                      iconKind: HomeOutlineKind.folder,
                      resolution: '—',
                      lastEdited:
                          widget.controller.projects
                              .where(
                                (project) =>
                                    _inFolderTree(project.folderId, folder.id),
                              )
                              .firstOrNull
                              ?.lastEditedLabel ??
                          'hace un momento',
                      created: folder.createdLabel,
                      onTap: () => _selectFolder(folder.id, toggle: false),
                      onDoubleTap: () =>
                          _startEditing('list-folder-${folder.id}'),
                      nameEditor: _inlineName(
                        'list-folder-${folder.id}',
                        folder.name,
                        (name) => widget.controller.renameFolder(folder, name),
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                      onContextMenu: (position) => _showHomeItemMenu(
                        folder: folder,
                        surface: 'list',
                        position: position,
                      ),
                    ),
                ]),
              )
            else
              AnimatedSize(
                duration: context.uiMotion(UiLabMotionTiming.panel),
                curve: Curves.easeInOutCubic,
                alignment: Alignment.topLeft,
                child: Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final folder in visibleFolders)
                      _FolderPreviewCard(
                        folder: folder,
                        width: cardWidth,
                        projects: widget.controller.projects
                            .where(
                              (project) =>
                                  _inFolderTree(project.folderId, folder.id),
                            )
                            .take(4)
                            .toList(),
                        onTap: () => _selectFolder(folder.id, toggle: false),
                        onDoubleTap: () =>
                            _startEditing('card-folder-${folder.id}'),
                        nameEditor: _inlineName(
                          'card-folder-${folder.id}',
                          folder.name,
                          (name) =>
                              widget.controller.renameFolder(folder, name),
                          fontSize: 12,
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        onContextMenu: (position) => _showHomeItemMenu(
                          folder: folder,
                          surface: 'card',
                          position: position,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _folderMoreButton(UiLabColors colors) {
    final expanded = _allFoldersVisible;
    return Material(
      color: colors.floating,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: ValueKey(
          expanded ? 'home-folder-show-less' : 'home-folder-show-more',
        ),
        onTap: () => setState(() => _allFoldersVisible = !expanded),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                expanded ? 'Ver menos' : 'Ver más',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 7),
              _lucide(
                expanded ? 'chevron-up' : 'chevron-down',
                colors.textSecondary,
                15,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProjectsPanel(
    List<HomeProject> projects,
    double width,
    double projectWidth,
  ) {
    final colors = context.uiColors;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _collectionHeading(
            'Proyectos',
            projects.length,
            'box',
            _projectsExpanded,
            () => setState(() => _projectsExpanded = !_projectsExpanded),
          ),
          if (_projectsExpanded) ...[
            const SizedBox(height: 14),
            if (projects.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No hay proyectos en esta carpeta.',
                  style: TextStyle(color: colors.textSecondary),
                ),
              )
            else if (_listMode)
              _homeListTable('projects', width, [
                for (final project in projects)
                  _HomeListRow(
                    id: 'home-list-project-${project.id}',
                    name: project.name,
                    iconKind: HomeOutlineKind.project,
                    resolution: '${project.width} × ${project.height} px',
                    lastEdited: project.lastEditedLabel,
                    created: project.createdLabel,
                    onTap: () => widget.onOpenProject(project),
                    onDoubleTap: () =>
                        _startEditing('list-project-${project.id}'),
                    nameEditor: _inlineName(
                      'list-project-${project.id}',
                      project.name,
                      (name) => widget.controller.renameProject(project, name),
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    onContextMenu: (position) => _showHomeItemMenu(
                      project: project,
                      surface: 'list',
                      position: position,
                    ),
                  ),
              ])
            else
              Wrap(
                spacing: 16,
                runSpacing: 19,
                children: [
                  for (final project in projects)
                    _ProjectCard(
                      project: project,
                      width: projectWidth,
                      onTap: () => widget.onOpenProject(project),
                      onDoubleTap: () =>
                          _startEditing('grid-project-${project.id}'),
                      nameEditor: _inlineName(
                        'grid-project-${project.id}',
                        project.name,
                        (name) =>
                            widget.controller.renameProject(project, name),
                        fontSize: 12,
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onContextMenu: (position) => _showHomeItemMenu(
                        project: project,
                        surface: 'grid',
                        position: position,
                      ),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _homeListTable(String section, double width, List<Widget> rows) {
    return ScrollConfiguration(
      behavior: const _HomeDragScrollBehavior(),
      child: SingleChildScrollView(
        key: ValueKey('home-list-table-$section'),
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width < 780 ? 780 : width,
          child: Column(
            children: [
              _HomeListHeader(section: section),
              ...rows,
            ],
          ),
        ),
      ),
    );
  }

  Widget _collectionHeading(
    String label,
    int count,
    String icon,
    bool expanded,
    VoidCallback onTap,
  ) {
    final colors = context.uiColors;
    return InkWell(
      key: ValueKey('home-toggle-${label.toLowerCase()}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _lucide(icon, colors.textSecondary, 18),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 7),
            Padding(
              key: ValueKey('home-count-${label.toLowerCase()}'),
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Text(
                '$count',
                style: TextStyle(
                  color: colors.textSecondary.withValues(alpha: .72),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 10),
            _lucide(
              expanded ? 'chevron-down' : 'chevron-right',
              colors.textSecondary,
              16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectCatalogControls(UiLabColors colors, bool compact) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('home-view-grid'),
          tooltip: 'Cuadrícula',
          color: _listMode ? colors.textSecondary : colors.accent,
          onPressed: () => setState(() => _listMode = false),
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
          icon: _lucide(
            'grid-2x2',
            _listMode ? colors.textSecondary : colors.accent,
            18,
          ),
        ),
        IconButton(
          key: const ValueKey('home-view-list'),
          tooltip: 'Lista',
          color: _listMode ? colors.accent : colors.textSecondary,
          onPressed: () => setState(() => _listMode = true),
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
          icon: _lucide(
            'list',
            _listMode ? colors.accent : colors.textSecondary,
            19,
          ),
        ),
        const SizedBox(width: 9),
        Material(
          key: _folderFilterAnchor,
          color: colors.floating,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: const ValueKey('home-folder-filter-button'),
            onTap: _showFolderFilter,
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 36,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _lucide('list-filter', colors.textSecondary, 18),
                    if (!compact) ...[
                      const SizedBox(width: 7),
                      Text(
                        'Filtro',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    if (_selectedFolderId != null) ...[
                      const SizedBox(width: 5),
                      Text(
                        '1',
                        style: TextStyle(color: colors.accent, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        UiLabFadeMenuButton<_SortChoice>(
          key: const ValueKey('home-sort-button'),
          tooltip: 'Ordenar proyectos',
          position: PopupMenuPosition.under,
          offset: const Offset(0, 6),
          constraints: const BoxConstraints(minWidth: 206, maxWidth: 240),
          onSelected: (choice) => setState(() {
            switch (choice) {
              case _SortChoice.size:
                _projectSort = _ProjectSort.size;
              case _SortChoice.age:
                _projectSort = _ProjectSort.age;
              case _SortChoice.name:
                _projectSort = _ProjectSort.name;
              case _SortChoice.ascending:
                _sortAscending = true;
              case _SortChoice.descending:
                _sortAscending = false;
            }
          }),
          itemBuilder: (_) => [
            _sortMenuItem(
              _SortChoice.size,
              'Tamaño',
              Icons.aspect_ratio_outlined,
              _projectSort == _ProjectSort.size,
            ),
            _sortMenuItem(
              _SortChoice.age,
              'Antigüedad',
              Icons.schedule_outlined,
              _projectSort == _ProjectSort.age,
            ),
            _sortMenuItem(
              _SortChoice.name,
              'Nombre',
              Icons.sort_by_alpha_rounded,
              _projectSort == _ProjectSort.name,
            ),
            const PopupMenuItem(
              enabled: false,
              height: 8,
              child: Divider(height: 1, color: Color(0xff3a3a3e)),
            ),
            _sortMenuItem(
              _SortChoice.ascending,
              'Ascendente',
              Icons.arrow_upward_rounded,
              _sortAscending,
            ),
            _sortMenuItem(
              _SortChoice.descending,
              'Descendente',
              Icons.arrow_downward_rounded,
              !_sortAscending,
            ),
          ],
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.floating,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _lucide('arrow-down-up', colors.textSecondary, 17),
                const SizedBox(width: 6),
                if (!compact) ...[
                  Text(
                    'Ordenar',
                    style: TextStyle(color: colors.textPrimary, fontSize: 11),
                  ),
                  const SizedBox(width: 3),
                ],
                _lucide('chevron-down', colors.textSecondary, 15),
              ],
            ),
          ),
        ),
      ],
    );
  }

  PopupMenuItem<_SortChoice> _sortMenuItem(
    _SortChoice choice,
    String label,
    IconData icon,
    bool selected,
  ) => PopupMenuItem(
    key: ValueKey('home-sort-${choice.name}'),
    value: choice,
    height: 43,
    child: _menuRow(
      icon,
      label,
      trailing: selected
          ? Icon(Icons.check_rounded, size: 16, color: context.uiColors.accent)
          : null,
    ),
  );

  String _folderMenuLabel(HomeFolder folder) {
    final names = <String>[folder.name];
    var parentId = folder.parentId;
    while (parentId != null) {
      final parent = widget.controller.folders
          .where((candidate) => candidate.id == parentId)
          .firstOrNull;
      if (parent == null) break;
      names.insert(0, parent.name);
      parentId = parent.parentId;
    }
    return names.join(' › ');
  }

  Future<void> _showFolderFilter() async {
    final box = _folderFilterAnchor.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    final anchor = box.localToGlobal(Offset.zero);
    final size = MediaQuery.sizeOf(context);
    final menuWidth = size.width < 314 ? size.width - 24 : 290.0;
    final left = anchor.dx.clamp(12.0, size.width - menuWidth - 12);
    final top = anchor.dy + box.size.height + 250 > size.height
        ? (anchor.dy - 256).clamp(12.0, size.height - 250)
        : anchor.dy + box.size.height + 6;
    var query = '';
    final result = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar filtro de carpetas',
      barrierColor: Colors.transparent,
      transitionDuration: context.uiMotion(UiLabMotionTiming.menu),
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: UiLabMotionTiming.menuFade,
              reverseCurve: UiLabMotionTiming.menuFade,
            ),
            child: child,
          ),
      pageBuilder: (menuContext, _, _) => StatefulBuilder(
        builder: (menuContext, updateMenu) {
          final colors = menuContext.uiColors;
          final folders = widget.controller.folders
              .where(
                (folder) =>
                    _folderMenuLabel(folder).toLowerCase().contains(query),
              )
              .toList();
          final listHeight = folders.isEmpty
              ? 43.0
              : folders.length >= 3
              ? 129.0
              : folders.length * 43.0;
          return Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: menuWidth,
                child: Material(
                  color: colors.menu,
                  elevation: 18,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colors.menuBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 39,
                          child: TextField(
                            key: const ValueKey('home-folder-filter-search'),
                            onChanged: (value) => updateMenu(() {
                              query = value.trim().toLowerCase();
                            }),
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 12,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Buscar carpeta',
                              hintStyle: TextStyle(color: colors.textSecondary),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                size: 17,
                                color: colors.textSecondary,
                              ),
                              filled: true,
                              fillColor: colors.floating,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: listHeight,
                          child: folders.isEmpty
                              ? Center(
                                  child: Text(
                                    'Sin carpetas',
                                    style: TextStyle(
                                      color: colors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: folders.length,
                                  itemExtent: 43,
                                  itemBuilder: (context, index) {
                                    final folder = folders[index];
                                    final selected =
                                        _selectedFolderId == folder.id;
                                    return InkWell(
                                      key: ValueKey('home-filter-${folder.id}'),
                                      borderRadius: BorderRadius.circular(7),
                                      onTap: () =>
                                          Navigator.of(menuContext)
                                              .pop(folder.id),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                        ),
                                        child: Row(
                                          children: [
                                            HomeOutlineIcon(
                                              kind: HomeOutlineKind.folder,
                                              color: colors.textSecondary,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                _folderMenuLabel(folder),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: colors.textPrimary,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            if (selected)
                                              Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                                color: colors.accent,
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        const Divider(height: 12),
                        InkWell(
                          key: const ValueKey('home-clear-filters'),
                          borderRadius: BorderRadius.circular(7),
                          onTap: () => Navigator.of(menuContext).pop(''),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 10,
                            ),
                            child: _menuRow(
                              Icons.filter_alt_off_outlined,
                              'Eliminar filtros',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || result == null) return;
    _selectFolder(result.isEmpty ? null : result, toggle: result.isNotEmpty);
  }

  Widget _buildLibraryContent(bool compact) {
    final colors = context.uiColors;
    final section = _viewSection;
    final samples = _visibleLibrarySamples;
    final kind = section == _HomeSection.templates
        ? HomeOutlineKind.template
        : HomeOutlineKind.component;
    final description = section == _HomeSection.templates
        ? 'Puntos de partida para crear nuevos proyectos.'
        : 'Grupos de objetos reutilizables dentro de tus proyectos.';
    final heading = _selectedLibraryItem != null
        ? _samplesFor(section)
              .firstWhere((sample) => sample.id == _selectedLibraryItem)
              .name
        : _selectedLibraryFolder ?? section.title;
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = compact ? 18.0 : 42.0;
        final contentWidth = constraints.maxWidth - inset * 2;
        final columns = contentWidth >= 690
            ? 3
            : contentWidth >= 440
            ? 2
            : 1;
        final cardWidth = (contentWidth - (columns - 1) * 16) / columns;
        return ColoredBox(
          color: colors.canvas,
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset, compact ? 23 : 44, inset, 35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (compact) ...[
                        IconButton(
                          key: const ValueKey('home-open-tree'),
                          tooltip: 'Biblioteca',
                          onPressed: _openDrawer,
                          icon: _lucide(
                            'panel-left-open',
                            colors.textSecondary,
                            21,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          heading,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: compact ? 21 : 27,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: TextStyle(color: colors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  _buildTopNavigation(compact),
                  const SizedBox(height: 30),
                  Text(
                    'EJEMPLOS · ${samples.length}',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (samples.isEmpty)
                    Text(
                      'No hay elementos en esta vista.',
                      style: TextStyle(color: colors.textSecondary),
                    )
                  else
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final sample in samples)
                          _LibrarySampleCard(
                            sample: sample,
                            section: section,
                            iconKind: kind,
                            width: cardWidth,
                            onTap: () => _selectLibrary(item: sample.id),
                          ),
                      ],
                    ),
                  const SizedBox(height: 24),
                  Text(
                    'Ejemplos visuales. Crear, importar y guardar como ${section.title.toLowerCase()} llegará más adelante.',
                    style: TextStyle(color: colors.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LibrarySampleCard extends StatelessWidget {
  const _LibrarySampleCard({
    required this.sample,
    required this.section,
    required this.iconKind,
    required this.width,
    required this.onTap,
  });

  final _LibrarySample sample;
  final _HomeSection section;
  final HomeOutlineKind iconKind;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Material(
      color: colors.panel,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        key: ValueKey('home-${section.name}-card-${sample.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: width,
          constraints: const BoxConstraints(minHeight: 142),
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: colors.menuBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeOutlineIcon(kind: iconKind, size: 25, color: colors.accent),
              const SizedBox(height: 20),
              Text(
                sample.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sample.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textSecondary, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CanvasPreset {
  const _CanvasPreset(this.name, this.width, this.height, this.icon);

  final String name;
  final int width;
  final int height;
  final IconData icon;
}

class _RenameableName extends StatefulWidget {
  const _RenameableName({
    required this.onActivate,
    required this.onRename,
    required this.child,
  });

  final VoidCallback? onActivate;
  final VoidCallback? onRename;
  final Widget child;

  @override
  State<_RenameableName> createState() => _RenameableNameState();
}

class _RenameableNameState extends State<_RenameableName> {
  Timer? _pendingTap;

  @override
  void dispose() {
    _pendingTap?.cancel();
    super.dispose();
  }

  void _tap() {
    if (widget.onRename == null) {
      widget.onActivate?.call();
      return;
    }
    if (_pendingTap != null) {
      _pendingTap!.cancel();
      _pendingTap = null;
      widget.onRename?.call();
      return;
    }
    _pendingTap = Timer(const Duration(milliseconds: 280), () {
      _pendingTap = null;
      if (mounted) widget.onActivate?.call();
    });
  }

  @override
  Widget build(BuildContext context) =>
      GestureDetector(onTap: _tap, child: widget.child);
}

class _InlineNameEditor extends StatefulWidget {
  const _InlineNameEditor({
    super.key,
    required this.initial,
    required this.style,
    required this.onDone,
  });

  final String initial;
  final TextStyle style;
  final ValueChanged<String?> onDone;

  @override
  State<_InlineNameEditor> createState() => _InlineNameEditorState();
}

class _InlineNameEditorState extends State<_InlineNameEditor> {
  late final TextEditingController _name;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.initial.length,
      );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _finish(String? value) {
    if (_finished) return;
    _finished = true;
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _finish(null);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextSelectionTheme(
        data: TextSelectionThemeData(
          selectionColor: colors.accent.withValues(alpha: .38),
          selectionHandleColor: colors.accent,
        ),
        child: TextField(
          controller: _name,
          autofocus: true,
          maxLines: 1,
          textInputAction: TextInputAction.done,
          onSubmitted: (value) => _finish(value),
          onTapOutside: (_) => _finish(_name.text),
          cursorColor: colors.accent,
          style: widget.style,
          decoration: const InputDecoration(
            isCollapsed: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }
}

class _FolderPreviewCard extends StatelessWidget {
  const _FolderPreviewCard({
    required this.folder,
    required this.width,
    required this.projects,
    required this.onTap,
    required this.onDoubleTap,
    this.nameEditor,
    required this.onContextMenu,
  });

  final HomeFolder folder;
  final double width;
  final List<HomeProject> projects;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final Widget? nameEditor;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Material(
      color: colors.panel,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('home-folder-card-${folder.id}'),
        onTap: onTap,
        onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
        onLongPress: () {
          final box = context.findRenderObject()! as RenderBox;
          onContextMenu(box.localToGlobal(box.size.center(Offset.zero)));
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: width,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.menuBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 64,
                child: Row(
                  children: [
                    for (
                      var index = 0;
                      index < (width >= 375 && projects.length >= 4 ? 4 : 3);
                      index++
                    ) ...[
                      if (index > 0) const SizedBox(width: 9),
                      Expanded(
                        child: ClipRRect(
                          key: ValueKey(
                            'home-folder-preview-${folder.id}-$index',
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: projects.length > index
                              ? RepaintBoundary(
                                  child: CustomPaint(
                                    painter: _ProjectThumbnailPainter(
                                      projects[index].id,
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                )
                              : CustomPaint(
                                  painter: _EmptyFolderSlotPainter(
                                    colors.menuBorder,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  HomeOutlineIcon(
                    kind: HomeOutlineKind.folder,
                    size: 23,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        nameEditor ??
                            _RenameableName(
                              onActivate: onTap,
                              onRename: onDoubleTap,
                              child: Text(
                                folder.name,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        const SizedBox(height: 3),
                        Text(
                          projects.isEmpty
                              ? 'Sin proyectos'
                              : 'Editado ${projects.first.lastEditedLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyFolderSlotPainter extends CustomPainter {
  const _EmptyFolderSlotPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      );
    for (final metric in path.computeMetrics()) {
      for (var offset = 0.0; offset < metric.length; offset += 7) {
        canvas.drawPath(metric.extractPath(offset, offset + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EmptyFolderSlotPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.width,
    required this.onTap,
    required this.onDoubleTap,
    this.nameEditor,
    required this.onContextMenu,
    this.keyPrefix = 'home-project',
  });

  final HomeProject project;
  final double width;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final Widget? nameEditor;
  final ValueChanged<Offset> onContextMenu;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Material(
      color: colors.panel,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey('$keyPrefix-${project.id}'),
        onTap: onTap,
        onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
        onLongPress: () {
          final box = context.findRenderObject()! as RenderBox;
          onContextMenu(box.localToGlobal(box.size.center(Offset.zero)));
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            border: Border.all(color: colors.menuBorder),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: keyPrefix == 'home-recent-project' || width >= 230
                    ? 16 / 9
                    : 3 / 2,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                  ),
                  child: keyPrefix == 'home-recent-project'
                      ? CustomPaint(
                          painter: _ProjectThumbnailPainter(project.id),
                        )
                      : RepaintBoundary(
                          child: CustomPaint(
                            painter: _ProjectThumbnailPainter(project.id),
                          ),
                        ),
                ),
              ),
              SizedBox(
                height: 61,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const HomeOutlineIcon(
                          kind: HomeOutlineKind.project,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            nameEditor ??
                                _RenameableName(
                                  onActivate: onTap,
                                  onRename: onDoubleTap,
                                  child: Text(
                                    project.name,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.fade,
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            const SizedBox(height: 3),
                            Text(
                              'Editado ${project.lastEditedLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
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
    );
  }
}

/// Small, deterministic UI-Lab artboards; real previews belong to project data.
class _ProjectThumbnailPainter extends CustomPainter {
  const _ProjectThumbnailPainter(this.projectId);

  final String projectId;

  void _rect(Canvas canvas, Rect rect, Color color, {double radius = 0}) {
    final paint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      paint,
    );
  }

  void _label(
    Canvas canvas,
    String value,
    double x,
    double y, {
    required Color color,
    double size = 12,
    FontWeight weight = FontWeight.w700,
    double width = 210,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Inter',
          color: color,
          fontSize: size,
          fontWeight: weight,
          height: 1.05,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 3,
    )..layout(maxWidth: width);
    painter.paint(canvas, Offset(x, y));
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final horizontalScale = size.width / 240;
    final verticalScale = size.height / 135;
    final scale = horizontalScale > verticalScale
        ? horizontalScale
        : verticalScale;
    canvas.translate(0, (size.height - 135 * scale) / 2);
    canvas.scale(scale);
    switch (projectId) {
      case 'landing':
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xff243786),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 36),
          const Color(0xff1dbb9b),
        );
        canvas.drawCircle(
          const Offset(200, 87),
          63,
          Paint()..color = const Color(0xff5865d9),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(12, 103, 88, 18),
          const Color(0xff1bd1a3),
          radius: 4,
        );
        _label(canvas, 'VECTORY', 14, 11, color: Colors.white, size: 10);
        _label(
          canvas,
          'Design without\nlimits.',
          14,
          55,
          color: Colors.white,
          size: 21,
        );
      case 'brand-board':
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xffeee5d9),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 88, 135),
          const Color(0xff233d39),
        );
        _label(canvas, 'FORMA', 12, 15, color: Colors.white, size: 15);
        _label(
          canvas,
          'Brand\nboard',
          103,
          28,
          color: const Color(0xff243d39),
          size: 19,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(103, 93, 30, 22),
          const Color(0xff668b78),
          radius: 3,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(139, 93, 30, 22),
          const Color(0xffd29f78),
          radius: 3,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(175, 93, 30, 22),
          const Color(0xfff5cdb2),
          radius: 3,
        );
      case 'social-post':
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xffef8296),
        );
        canvas.drawCircle(
          const Offset(187, 76),
          68,
          Paint()..color = const Color(0xffffca6d),
        );
        _label(
          canvas,
          'NEW\nENERGY',
          15,
          28,
          color: const Color(0xff422b49),
          size: 27,
        );
        _label(
          canvas,
          'SOCIAL CAMPAIGN',
          16,
          105,
          color: const Color(0xff422b49),
          size: 8,
        );
      case 'campaign-cover':
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xff233c3a),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(105, 0, 135, 135),
          const Color(0xff9ed8b2),
        );
        canvas.drawCircle(
          const Offset(190, 64),
          43,
          Paint()..color = const Color(0xffe9f1cf),
        );
        _label(canvas, 'MAKE\nSPACE', 15, 39, color: Colors.white, size: 25);
        _label(canvas, 'CAMPAIGN 2026', 15, 110, color: Colors.white, size: 8);
      case 'app-icon':
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xff6b71ce),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(85, 25, 70, 70),
          Colors.white,
          radius: 16,
        );
        canvas.drawCircle(
          const Offset(120, 60),
          22,
          Paint()..color = const Color(0xff536bc6),
        );
        _label(canvas, 'V', 112, 43, color: Colors.white, size: 31);
        _label(canvas, 'APP ICON', 93, 107, color: Colors.white, size: 10);
      case 'story-ad':
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xff243344),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(132, 0, 108, 135),
          const Color(0xffe97758),
        );
        canvas.drawCircle(
          const Offset(190, 60),
          38,
          Paint()..color = const Color(0xffffc98e),
        );
        _label(
          canvas,
          'TELL\nYOUR\nSTORY',
          16,
          25,
          color: Colors.white,
          size: 23,
        );
      default:
        _rect(
          canvas,
          const Rect.fromLTWH(0, 0, 240, 135),
          const Color(0xffdce4ed),
        );
        _rect(
          canvas,
          const Rect.fromLTWH(21, 15, 198, 105),
          Colors.white,
          radius: 4,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(34, 30, 84, 7),
          const Color(0xff435f86),
          radius: 2,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(34, 47, 145, 4),
          const Color(0xffbbc9d7),
          radius: 2,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(34, 61, 67, 43),
          const Color(0xff82abd3),
          radius: 3,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(111, 61, 87, 12),
          const Color(0xffd8e2ea),
          radius: 2,
        );
        _rect(
          canvas,
          const Rect.fromLTWH(111, 80, 66, 12),
          const Color(0xffd8e2ea),
          radius: 2,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ProjectThumbnailPainter oldDelegate) =>
      oldDelegate.projectId != projectId;
}

const _listResolutionWidth = 150.0;
const _listModifiedWidth = 160.0;
const _listCreatedWidth = 140.0;

class _HomeListHeader extends StatelessWidget {
  const _HomeListHeader({required this.section});

  final String section;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final style = TextStyle(
      color: colors.textSecondary,
      fontSize: 11,
      fontWeight: FontWeight.w500,
    );
    return Container(
      key: ValueKey('home-list-header-$section'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 13),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.menuBorder.withValues(alpha: .55)),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: Text('Nombre', style: style)),
          SizedBox(
            width: _listResolutionWidth,
            child: Text('Resolución', style: style),
          ),
          SizedBox(
            width: _listModifiedWidth,
            child: Text('Última edición', style: style),
          ),
          SizedBox(
            width: _listCreatedWidth,
            child: Text('Creado', style: style),
          ),
        ],
      ),
    );
  }
}

class _HomeListRow extends StatelessWidget {
  const _HomeListRow({
    required this.id,
    required this.name,
    required this.iconKind,
    required this.resolution,
    required this.lastEdited,
    required this.created,
    required this.onTap,
    required this.onDoubleTap,
    this.nameEditor,
    required this.onContextMenu,
  });

  final String id;
  final String name;
  final HomeOutlineKind iconKind;
  final String resolution;
  final String lastEdited;
  final String created;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final Widget? nameEditor;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey(id),
        onTap: onTap,
        onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
        onLongPress: () {
          final box = context.findRenderObject()! as RenderBox;
          onContextMenu(box.localToGlobal(box.size.center(Offset.zero)));
        },
        borderRadius: BorderRadius.circular(7),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 27,
                      height: 27,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: iconKind == HomeOutlineKind.project
                            ? colors.accent.withValues(alpha: .14)
                            : colors.floating,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: HomeOutlineIcon(
                        kind: iconKind,
                        color: iconKind == HomeOutlineKind.project
                            ? colors.accent
                            : colors.textSecondary,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child:
                          nameEditor ??
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _RenameableName(
                              onActivate: onTap,
                              onRename: onDoubleTap,
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                    ),
                  ],
                ),
              ),
              _HomeListCell(resolution, width: _listResolutionWidth),
              _HomeListCell(lastEdited, width: _listModifiedWidth),
              _HomeListCell(created, width: _listCreatedWidth),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeListCell extends StatelessWidget {
  const _HomeListCell(this.value, {required this.width});

  final String value;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.uiColors.textSecondary, fontSize: 12),
    ),
  );
}

class _HomeDragScrollBehavior extends MaterialScrollBehavior {
  const _HomeDragScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };
}

/// Clips any renderer fringe in the already transparent end of the fade.
class _RecentEdgeClipper extends CustomClipper<Rect> {
  const _RecentEdgeClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, (size.width - 3).clamp(0.0, size.width), size.height);

  @override
  bool shouldReclip(covariant _RecentEdgeClipper oldClipper) => false;
}

typedef _ProjectDraft = ({String name, int width, int height});

class _CreateProjectForm extends StatefulWidget {
  const _CreateProjectForm({required this.onBack, required this.onCreate});

  final VoidCallback onBack;
  final ValueChanged<_ProjectDraft> onCreate;

  @override
  State<_CreateProjectForm> createState() => _CreateProjectFormState();
}

class _CreateProjectFormState extends State<_CreateProjectForm> {
  final _name = TextEditingController();
  final _width = TextEditingController(text: '1920');
  final _height = TextEditingController(text: '1080');
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final width = int.tryParse(_width.text.trim());
    final height = int.tryParse(_height.text.trim());
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre para el proyecto.');
      return;
    }
    if (width == null ||
        height == null ||
        width < 1 ||
        height < 1 ||
        width > 16384 ||
        height > 16384) {
      setState(() => _error = 'El tamaño debe estar entre 1 y 16 384 px.');
      return;
    }
    widget.onCreate((name: name, width: width, height: height));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Padding(
      key: const ValueKey('home-create-form'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const ValueKey('home-create-back'),
            onTap: widget.onBack,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                const Icon(Icons.arrow_back_rounded, size: 17),
                const SizedBox(width: 9),
                Text(
                  'Crear proyecto',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _field(label: 'Nombre', controller: _name, autofocus: true),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: _field(
                  label: 'Ancho · px',
                  controller: _width,
                  number: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  label: 'Alto · px',
                  controller: _height,
                  number: true,
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 9),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xffef8888), fontSize: 11),
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const ValueKey('home-confirm-create'),
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
              ),
              child: const Text('Crear'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    bool number = false,
    bool autofocus = false,
  }) {
    final colors = context.uiColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: colors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 7),
        TextField(
          key: ValueKey('home-field-$label'),
          controller: controller,
          autofocus: autofocus,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          inputFormatters: number
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          onSubmitted: (_) => _submit(),
          style: TextStyle(color: colors.textPrimary, fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colors.floating,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colors.menuBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colors.menuBorder),
            ),
          ),
        ),
      ],
    );
  }
}
