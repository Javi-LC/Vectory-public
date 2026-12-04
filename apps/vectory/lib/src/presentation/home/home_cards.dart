part of '../editor_workspace_home.dart';

// Value/callback components ported from the approved Lab, without demo artboards.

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
    final colors = context.homeColors;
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
    final colors = context.homeColors;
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
                                      projects[index].artboard,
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
    final colors = context.homeColors;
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
                          painter: _ProjectThumbnailPainter(project.artboard),
                        )
                      : RepaintBoundary(
                          child: CustomPaint(
                            painter: _ProjectThumbnailPainter(project.artboard),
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
                        child: HomeOutlineIcon(
                          kind: HomeOutlineKind.project,
                          size: 15,
                          color: colors.onAccent,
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

/// Real document preview: vector paint shared with the editor and PNG export.
class _ProjectThumbnailPainter extends CustomPainter {
  const _ProjectThumbnailPainter(this.artboard);
  final Artboard artboard;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final scale =
        (size.width / artboard.size.width < size.height / artboard.size.height)
        ? size.width / artboard.size.width
        : size.height / artboard.size.height;
    canvas.translate(
      (size.width - artboard.size.width * scale) / 2,
      (size.height - artboard.size.height * scale) / 2,
    );
    canvas.scale(scale);
    paintArtboardContent(canvas, artboard);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProjectThumbnailPainter old) => artboard != old.artboard;
}

const _listResolutionWidth = 150.0;
const _listModifiedWidth = 160.0;
const _listCreatedWidth = 140.0;

class _HomeListHeader extends StatelessWidget {
  const _HomeListHeader({required this.section});

  final String section;

  @override
  Widget build(BuildContext context) {
    final colors = context.homeColors;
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
    final colors = context.homeColors;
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
      style: TextStyle(color: context.homeColors.textSecondary, fontSize: 12),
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
    final colors = context.homeColors;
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
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 11,
              ),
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
    final colors = context.homeColors;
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
