part of '../editor_workspace_home.dart';

/// Approved UI Lab layout; actions are provided by WorkspaceHomeController.
mixin _HomeCreation on _HomePageStateBase {
  @override
  Widget _createProjectButton(bool compact) {
    final colors = context.homeColors;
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
          duration: context.homeMotion(HomeMotion.menu),
          curve: HomeMotion.menuFade,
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
                  duration: context.homeQuickMotion,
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
            duration: context.homeQuickMotion,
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

  Widget _createMenuContent(HomeColors colors) {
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
            _HomeImportForm(
              onImport: (source) {
                final project = widget.controller.importProject(
                  source,
                  folderId: _selectedFolderId,
                );
                _createMenuController.close();
                widget.onOpenProject(project);
              },
            ),
          ],
        );
    }
  }

  Widget _createMenuBack(String label, HomeColors colors) => InkWell(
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
              ? _lucide('chevron-right', context.homeColors.textSecondary, 14)
              : Text(
                  detail,
                  style: TextStyle(
                    color: context.homeColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
        ),
      ),
    ),
  );

  @override
  Widget _menuRow(IconData icon, String label, {Widget? trailing}) {
    final colors = context.homeColors;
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
}
