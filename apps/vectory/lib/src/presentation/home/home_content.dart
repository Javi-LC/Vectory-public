part of '../editor_workspace_home.dart';

/// Approved UI Lab layout; actions are provided by WorkspaceHomeController.
mixin _HomeContent on _HomePageStateBase {
  Widget _buildTrashContent(bool compact) {
    final colors = context.homeColors;
    final query = _search.text.trim().toLowerCase();
    final folders = widget.controller.trashFolders
        .where((f) => query.isEmpty || f.name.toLowerCase().contains(query))
        .toList();
    final projects = _trashSamples
        .where((p) => query.isEmpty || p.name.toLowerCase().contains(query))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Papelera',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Recupera proyectos y carpetas sin eliminar sus archivos.',
          style: TextStyle(color: colors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 16),
        if (folders.isEmpty && projects.isEmpty)
          Text(
            query.isEmpty
                ? 'La Papelera está vacía.'
                : 'No hay elementos que coincidan.',
            key: const ValueKey('home-trash-empty'),
            style: TextStyle(color: colors.textSecondary),
          ),
        for (final folder in folders)
          ListTile(
            key: ValueKey('home-trash-folder-card-${folder.id}'),
            contentPadding: EdgeInsets.zero,
            leading: HomeOutlineIcon(
              kind: HomeOutlineKind.folder,
              color: colors.textSecondary,
            ),
            title: Text(folder.name),
            trailing: TextButton(
              onPressed: () => widget.controller.restoreFolder(folder),
              child: const Text('Restaurar'),
            ),
          ),
        for (final project in projects)
          ListTile(
            key: ValueKey('home-trash-project-${project.id}'),
            contentPadding: EdgeInsets.zero,
            leading: HomeOutlineIcon(
              kind: HomeOutlineKind.project,
              color: colors.textSecondary,
            ),
            title: Text(
              project.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${project.width} × ${project.height} px',
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
            trailing: TextButton(
              key: ValueKey('home-restore-project-${project.id}'),
              onPressed: () => widget.controller.restoreProject(project),
              child: const Text('Restaurar'),
            ),
          ),
      ],
    );
  }

  Widget _buildContent(bool compact) {
    final colors = context.homeColors;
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
                  if (!_showAll && _viewSection == _HomeSection.trash)
                    _buildTrashContent(compact)
                  else if (!_showAll && _viewSection != _HomeSection.projects)
                    _buildLibraryContent(compact)
                  else ...[
                    _buildFolderPanel(contentWidth, compact),
                    const SizedBox(height: 26),
                    _buildProjectsPanel(
                      projects,
                      contentWidth,
                      projectCardWidth,
                    ),
                  ],
                  if (widget.controller.persistenceError != null ||
                      widget.workspace.catalogError != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      widget.controller.persistenceError ??
                          widget.workspace.catalogError!,
                      key: const ValueKey('home-catalog-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                    if (widget.controller.persistenceError != null)
                      TextButton(
                        onPressed: widget.controller.retryPersistence,
                        child: const Text('Reintentar'),
                      ),
                  ],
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

  @override
  double _folderCardWidth(double available, int itemCount, bool compact) {
    const gap = 16.0;
    if (itemCount < 2) return available.clamp(0.0, compact ? 560.0 : 322.0);
    final minWidth = compact ? 280.0 : 270.0;
    final columns = ((available + gap) / (minWidth + gap)).floor().clamp(
      1,
      itemCount,
    );
    final filledWidth = (available - (columns - 1) * gap) / columns;
    return filledWidth.clamp(0.0, compact ? 560.0 : 322.0);
  }
}
