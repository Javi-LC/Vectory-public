part of '../editor_workspace_home.dart';

/// Approved UI Lab layout; actions are provided by WorkspaceHomeController.
mixin _HomeCollections on _HomePageStateBase {
  @override
  Widget _buildRecentPanel(double width, bool compact) {
    final colors = context.homeColors;
    final recent = [...widget.controller.projects]
      ..sort(
        (a, b) => (b.modifiedAt ?? DateTime(1970)).compareTo(
          a.modifiedAt ?? DateTime(1970),
        ),
      );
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

  @override
  Widget _buildFolderPanel(double width, bool compact) {
    final folders = widget.controller.folders
        .where(
          (folder) =>
              folder.parentId == _selectedFolderId &&
              folder.name.toLowerCase().contains(
                _search.text.trim().toLowerCase(),
              ),
        )
        .toList();
    final colors = context.homeColors;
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
                duration: context.homeMotion(HomeMotion.panel),
                curve: Curves.easeInOutCubic,
                alignment: Alignment.topLeft,
                child: _homeListTable('folders', width, [
                  for (final folder in visibleFolders)
                    _HomeListRow(
                      id: 'home-list-folder-${folder.id}',
                      name: folder.name,
                      iconKind: HomeOutlineKind.folder,
                      resolution: '—',
                      lastEdited: widget.controller.folderEditedLabel(folder),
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
                duration: context.homeMotion(HomeMotion.panel),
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
                        projects: widget.controller
                            .projectsInFolder(folder.id)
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

  Widget _folderMoreButton(HomeColors colors) {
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

  @override
  Widget _buildProjectsPanel(
    List<HomeProject> projects,
    double width,
    double projectWidth,
  ) {
    final colors = context.homeColors;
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
    final colors = context.homeColors;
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

  @override
  Widget _projectCatalogControls(HomeColors colors, bool compact) {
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
        HomeFadeMenuButton<_SortChoice>(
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
            EditorMenuItem(
              enabled: false,
              height: 8,
              child: Divider(height: 1, color: colors.menuBorder),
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

  EditorMenuItem<_SortChoice> _sortMenuItem(
    _SortChoice choice,
    String label,
    IconData icon,
    bool selected,
  ) => EditorMenuItem(
    key: ValueKey('home-sort-${choice.name}'),
    value: choice,
    child: _menuRow(
      icon,
      label,
      trailing: selected
          ? Icon(
              Icons.check_rounded,
              size: 16,
              color: context.homeColors.accent,
            )
          : null,
    ),
  );

  @override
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
      transitionDuration: context.homeMotion(HomeMotion.menu),
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: HomeMotion.menuFade,
              reverseCurve: HomeMotion.menuFade,
            ),
            child: child,
          ),
      pageBuilder: (menuContext, _, _) => StatefulBuilder(
        builder: (menuContext, updateMenu) {
          final colors = menuContext.homeColors;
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

  @override
  Widget _buildLibraryContent(bool compact) {
    final colors = context.homeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _viewSection.title,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'No hay elementos en esta biblioteca.',
          style: TextStyle(color: colors.textSecondary),
        ),
        const SizedBox(height: 12),
        Text(
          'Guardar e importar ${_viewSection.title.toLowerCase()} estará disponible en un incremento posterior.',
          style: TextStyle(color: colors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}
