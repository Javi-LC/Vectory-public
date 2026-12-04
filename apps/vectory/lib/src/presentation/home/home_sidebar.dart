part of '../editor_workspace_home.dart';

/// Approved UI Lab layout; actions are provided by WorkspaceHomeController.
mixin _HomeSidebar on _HomePageStateBase {
  Widget _buildActivityRail() {
    final colors = context.homeColors;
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
    final colors = context.homeColors;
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
                    duration: context.homeQuickMotion,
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
    final colors = context.homeColors;
    return Container(
      key: const ValueKey('home-sidebar'),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(right: BorderSide(color: colors.divider)),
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
                duration: context.homeMotion(HomeMotion.content),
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
    final colors = context.homeColors;
    return Container(
      key: ValueKey('home-section-${section.name}'),
      height: 44,
      padding: const EdgeInsets.only(left: 17, right: 6),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.divider)),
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
    final colors = context.homeColors;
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
                controller: _treeScroll,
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
        for (final folder in widget.controller.trashFolders)
          _navRow(
            id: 'home-trash-folder-${folder.id}',
            label: folder.name,
            outlineIcon: HomeOutlineKind.folder,
            selected: false,
            trailing: IconButton(
              tooltip: 'Restaurar carpeta',
              icon: _lucide('rotate-ccw', context.homeColors.textSecondary, 18),
              onPressed: () => widget.controller.restoreFolder(folder),
            ),
            onTap: null,
          ),
        for (final project in _trashSamples)
          _navRow(
            id: 'home-trash-tree-${project.id}',
            label: project.name,
            outlineIcon: HomeOutlineKind.project,
            selected: false,
            trailing: IconButton(
              tooltip: 'Restaurar proyecto',
              icon: _lucide('rotate-ccw', context.homeColors.textSecondary, 18),
              onPressed: () => widget.controller.restoreProject(project),
            ),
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
              ? context.homeColors.textPrimary
              : context.homeColors.textSecondary,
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
    final colors = context.homeColors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12 + (depth * 14.0).clamp(0.0, 48.0),
        2,
        12,
        2,
      ),
      child: GestureDetector(
        onSecondaryTapDown: onContextMenu == null
            ? null
            : (details) => onContextMenu(details.globalPosition),
        onLongPressStart: onContextMenu == null
            ? null
            : (details) => onContextMenu(details.globalPosition),
        child: AnimatedContainer(
          duration: context.homeQuickMotion,
          curve: HomeMotion.enter,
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
}
