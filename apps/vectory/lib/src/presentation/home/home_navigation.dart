part of '../editor_workspace_home.dart';

/// Approved UI Lab layout; actions are provided by WorkspaceHomeController.
mixin _HomeNavigation on _HomePageStateBase {
  @override
  Widget _buildTopNavigation(bool compact) {
    final colors = context.homeColors;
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
    final colors = context.homeColors;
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
    final colors = context.homeColors;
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

  @override
  Widget _lucide(String name, Color color, double size) => SvgPicture.asset(
    'assets/icons/lucide-$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
