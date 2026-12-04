import 'package:flutter/material.dart';

import 'editor_shell_style.dart';
import 'editor_icons.dart';
import 'editor_tool.dart';
import 'editor_camera.dart';
import '../core/model/vectory_document.dart';
import 'editor_menu.dart';

/// The Lab zoom pill, bound to the persistent editor camera.
final class EditorZoomControl extends StatelessWidget {
  const EditorZoomControl({
    required this.camera,
    required this.anchor,
    required this.onFit,
    super.key,
  });
  final EditorCamera camera;
  final Offset anchor;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: camera,
    builder: (context, _) {
      final colors = EditorShellStyle.colorsOf(context);
      Widget button(
        IconData icon,
        String label,
        VoidCallback action,
        String key,
      ) => Tooltip(
        message: label,
        child: InkWell(
          key: Key(key),
          onTap: action,
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, size: 15, color: colors.muted),
          ),
        ),
      );
      return Container(
        key: const Key('desktop-zoom-control'),
        height: 34,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: colors.floating,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(
              Icons.remove_rounded,
              'Alejar',
              () => camera.zoomTo(camera.geometry.scale / 1.1, anchor),
              'zoom-out',
            ),
            Tooltip(
              message: '100 % · doble clic para encajar',
              child: GestureDetector(
                key: const Key('zoom-value'),
                onTap: () => camera.zoomTo(1, anchor),
                onDoubleTap: onFit,
                child: SizedBox(
                  width: 50,
                  child: Center(
                    child: Text(
                      '${(camera.geometry.scale * 100).round()}%',
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            button(
              Icons.add_rounded,
              'Acercar',
              () => camera.zoomTo(camera.geometry.scale * 1.1, anchor),
              'zoom-in',
            ),
          ],
        ),
      );
    },
  );
}

final class EditorToolRail extends StatelessWidget {
  const EditorToolRail({
    required this.activeSection,
    required this.onSelected,
    required this.showTextTool,
    super.key,
  });

  final EditorCanvasMode? activeSection;
  final ValueChanged<EditorCanvasMode> onSelected;
  final bool showTextTool;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: EditorShellStyle.colorsOf(context).floating,
      elevation: 3,
      shadowColor: Colors.black54,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 42,
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EditorShellStyle.colorsOf(context).border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final section in EditorCanvasMode.values)
              if (section != EditorCanvasMode.text || showTextTool)
                _SectionButton(
                  section: section,
                  selected: activeSection == section,
                  onTap: () => onSelected(section),
                ),
          ],
        ),
      ),
    );
  }
}

final class EditorMobileToolDock extends StatelessWidget {
  const EditorMobileToolDock({
    required this.activeSection,
    required this.layersOpen,
    required this.onLayers,
    required this.onSelected,
    required this.showTextTool,
    super.key,
  });

  final EditorCanvasMode? activeSection;
  final bool layersOpen;
  final VoidCallback onLayers;
  final ValueChanged<EditorCanvasMode> onSelected;
  final bool showTextTool;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EditorShellStyle.colorsOf(context).floating,
          border: Border(
            top: BorderSide(color: EditorShellStyle.colorsOf(context).border),
          ),
        ),
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              Expanded(
                child: _DockButton(
                  key: const Key('layers-button'),
                  label: 'Capas',
                  icon: EditorGlyph.layers,
                  selected: layersOpen,
                  onTap: onLayers,
                ),
              ),
              for (final section in EditorCanvasMode.values)
                if (section != EditorCanvasMode.text || showTextTool)
                  Expanded(
                    child: _DockButton(
                      key: Key('mobile-tool-${section.name}'),
                      label: section.shortLabel,
                      icon: section.icon,
                      selected: !layersOpen && activeSection == section,
                      onTap: () => onSelected(section),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _CreationAction { image }

final class EditorCreationDock extends StatefulWidget {
  const EditorCreationDock({
    required this.onCursor,
    required this.onRectangle,
    required this.onText,
    required this.onGroup,
    this.onShape,
    this.onImage,
    super.key,
  });

  final VoidCallback onCursor;
  final VoidCallback onRectangle;
  final VoidCallback onText;
  final VoidCallback onGroup;
  final VoidCallback? onImage;
  final ValueChanged<ShapeKind>? onShape;

  @override
  State<EditorCreationDock> createState() => _EditorCreationDockState();
}

final class _EditorCreationDockState extends State<EditorCreationDock> {
  ShapeKind _shape = ShapeKind.rectangle;
  bool _menuOpen = false;

  void _create(ShapeKind shape) {
    setState(() => _shape = shape);
    if (widget.onShape case final action?) {
      action(shape);
    } else {
      widget.onRectangle();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: EditorShellStyle.colorsOf(context).floating,
      elevation: 6,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: EditorShellStyle.colorsOf(context).border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DockAction(
              key: const Key('cursor-button'),
              icon: EditorGlyph.cursor,
              tooltip: 'Deseleccionar',
              onTap: widget.onCursor,
            ),
            IconButton(
              key: const Key('create-rectangle-button'),
              tooltip: 'Crear ${shapeLabel(_shape)}',
              onPressed: () => _create(_shape),
              constraints: const BoxConstraints.tightFor(width: 40, height: 42),
              icon: EditorShapeGlyph(_shape),
            ),
            EditorMenuButton<Object>(
              key: const Key('create-shape-menu'),
              width: EditorMenuStyle.compactWidth,
              tooltip: 'Añadir objeto',
              onOpened: () => setState(() => _menuOpen = true),
              onClosed: () => setState(() => _menuOpen = false),
              onSelected: (item) {
                if (item is ShapeKind) _create(item);
                if (item == _CreationAction.image) widget.onImage?.call();
              },
              itemBuilder: (context) => [
                for (final shape in ShapeKind.values)
                  EditorMenuItem<Object>(
                    value: shape,
                    enabled:
                        shape == ShapeKind.rectangle || widget.onShape != null,
                    child: Row(
                      children: [
                        EditorShapeGlyph(shape, size: 19),
                        const SizedBox(width: 13),
                        Expanded(child: Text(shapeLabel(shape))),
                      ],
                    ),
                  ),
                if (widget.onImage != null)
                  const EditorMenuItem<Object>(
                    key: Key('import-image-menu-item'),
                    value: _CreationAction.image,
                    child: Row(
                      children: [
                        EditorIcon(EditorGlyph.image, size: 19),
                        SizedBox(width: 13),
                        Expanded(child: Text('Imagen')),
                      ],
                    ),
                  ),
              ],
              child: AnimatedContainer(
                duration: EditorShellStyle.quickMotion(context),
                width: 23,
                height: 30,
                decoration: BoxDecoration(
                  color: _menuOpen
                      ? Theme.of(context).colorScheme.primary
                            .withValues(alpha: .14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: AnimatedRotation(
                  turns: _menuOpen ? .5 : 0,
                  duration: EditorShellStyle.quickMotion(context),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: _menuOpen
                        ? Theme.of(context).colorScheme.primary
                        : EditorShellStyle.colorsOf(context).muted,
                  ),
                ),
              ),
            ),
            _DockAction(
              key: const Key('create-text-button'),
              icon: EditorGlyph.text,
              tooltip: 'Crear texto',
              onTap: widget.onText,
            ),
            _DockAction(
              key: const Key('create-group-button'),
              icon: EditorGlyph.group,
              tooltip: 'Crear grupo',
              onTap: widget.onGroup,
            ),
          ],
        ),
      ),
    );
  }
}

final class _SectionButton extends StatelessWidget {
  const _SectionButton({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final EditorCanvasMode section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: '${section.label} (Alt+${section.index + 1})',
      child: Semantics(
        button: true,
        selected: selected,
        label: section.label,
        child: InkWell(
          key: Key('desktop-tool-${section.name}'),
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: AnimatedContainer(
            duration: EditorShellStyle.quickMotion(context),
            width: 34,
            height: 34,
            margin: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: selected ? accent.withValues(alpha: 0.14) : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: EditorIcon(
              section.icon,
              size: 17,
              color: selected
                  ? accent
                  : EditorShellStyle.colorsOf(context).muted,
            ),
          ),
        ),
      ),
    );
  }
}

final class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final EditorGlyph icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : EditorShellStyle.colorsOf(context).muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EditorIcon(icon, size: 22, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, height: 1.2, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

final class _DockAction extends StatelessWidget {
  const _DockAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  final EditorGlyph icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: EditorIcon(icon, size: 21),
      constraints: const BoxConstraints.tightFor(width: 44, height: 42),
    );
  }
}
