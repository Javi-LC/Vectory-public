import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter_svg/flutter_svg.dart';

import 'editor_shell_style.dart';

/// Standard action row. Taller entries are reserved for embedded forms/help.
class EditorMenuItem<T> extends PopupMenuItem<T> {
  const EditorMenuItem({
    required super.child,
    super.key,
    super.value,
    super.enabled,
    super.onTap,
    super.height = EditorMenuStyle.rowHeight,
    super.padding = const EdgeInsets.symmetric(
      horizontal: EditorMenuStyle.horizontalInset,
    ),
  });
}

/// The item layout used by the color library and other context menus.
class EditorContextMenuItem<T> extends EditorMenuItem<T> {
  EditorContextMenuItem({
    required this.label,
    required super.value,
    this.icon,
    this.shortcut,
    this.submenu = false,
    bool destructive = false,
    super.enabled,
    super.key,
  }) : super(
         padding: const EdgeInsets.symmetric(horizontal: 18),
         child: _ContextMenuRow(
           label: label,
           icon: icon,
           shortcut: shortcut,
           submenu: submenu,
           destructive: destructive,
         ),
       );

  final String label;
  final String? icon;
  final String? shortcut;
  final bool submenu;

  double widthOf(BuildContext context) {
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: Theme.of(context).textTheme.bodyMedium?.merge(style) ?? style,
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return 36 +
        (icon == null ? 0 : 30) +
        measure(label, _ContextMenuRow.labelStyle) +
        (submenu
            ? 34
            : shortcut == null
            ? 0
            : 18 + measure(shortcut!, _ContextMenuRow.shortcutStyle));
  }
}

class EditorContextMenuDivider<T> extends EditorMenuItem<T> {
  const EditorContextMenuDivider({super.key})
    : super(
        enabled: false,
        height: 9,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: const Divider(height: 1, color: Color(0xff3a3a3e)),
      );
}

class _ContextMenuRow extends StatelessWidget {
  const _ContextMenuRow({
    required this.label,
    required this.icon,
    required this.shortcut,
    required this.submenu,
    required this.destructive,
  });

  static const labelStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );
  static const shortcutStyle = TextStyle(fontSize: 11);
  final String label;
  final String? icon;
  final String? shortcut;
  final bool submenu;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final color = destructive ? const Color(0xffff7777) : colors.text;
    final iconColor = destructive
        ? Color.lerp(color, colors.muted, .18)!
        : Color.lerp(colors.text, colors.muted, .65)!;
    return Row(
      children: [
        if (icon case final glyph?) ...[
          SizedBox.square(
            dimension: 18,
            child: Center(child: _icon(glyph, iconColor)),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle.copyWith(color: color),
          ),
        ),
        if (submenu || shortcut != null) ...[
          const SizedBox(width: 18),
          if (submenu)
            _icon('lucide-chevron-right', colors.muted)
          else
            Text(shortcut!, style: shortcutStyle.copyWith(color: colors.muted)),
        ],
      ],
    );
  }

  Widget _icon(String name, Color color) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: 16,
    height: 16,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

Future<T?> showEditorContextMenu<T>({
  required BuildContext context,
  required Offset anchor,
  required List<EditorMenuItem<T>> items,
  double? width,
}) => showEditorMenu<T>(
  context: context,
  anchor: anchor,
  items: items,
  width:
      width ??
      items
          .whereType<EditorContextMenuItem<T>>()
          .fold<double>(
            156,
            (width, item) =>
                math.max(width, item.widthOf(context).ceilToDouble()),
          )
          .clamp(156.0, EditorMenuStyle.width),
);

/// A full-size contextual menu that fades without growing from a corner.
Future<T?> showEditorMenu<T>({
  required BuildContext context,
  required Offset anchor,
  required List<PopupMenuEntry<T>> items,
  double width = EditorMenuStyle.width,
}) {
  if (items.isEmpty) return Future<T?>.value();
  final screen = MediaQuery.sizeOf(context);
  final safe = MediaQuery.paddingOf(context);
  final menuWidth = width.clamp(
    1.0,
    math.max(1.0, screen.width - EditorMenuStyle.safeInset * 2),
  );
  final menuHeight = items.fold<double>(
    EditorMenuStyle.verticalInset * 2,
    (height, item) => height + item.height,
  );
  final maxHeight = math.max(
    1.0,
    screen.height - safe.vertical - EditorMenuStyle.safeInset * 2,
  );
  final height = math.min(menuHeight, maxHeight);
  final left = anchor.dx.clamp(
    EditorMenuStyle.safeInset,
    math.max(
      EditorMenuStyle.safeInset,
      screen.width - menuWidth - EditorMenuStyle.safeInset,
    ),
  );
  final top =
      anchor.dy + height >
          screen.height - safe.bottom - EditorMenuStyle.safeInset
      ? (anchor.dy - height).clamp(
          safe.top + EditorMenuStyle.safeInset,
          math.max(
            safe.top + EditorMenuStyle.safeInset,
            screen.height - safe.bottom - height - EditorMenuStyle.safeInset,
          ),
        )
      : anchor.dy.clamp(
          safe.top + EditorMenuStyle.safeInset,
          math.max(
            safe.top + EditorMenuStyle.safeInset,
            screen.height - safe.bottom - height - EditorMenuStyle.safeInset,
          ),
        );
  // Wrapped labels and larger text may grow beyond the nominal row height.
  final availableHeight = math.min(
    maxHeight,
    math.max(
      1.0,
      screen.height - safe.bottom - top - EditorMenuStyle.safeInset,
    ),
  );
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: false,
    requestFocus: true,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: EditorShellStyle.menuMotion(context),
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOutCubic,
            reverseCurve: Curves.easeInOutCubic,
          ),
          child: child,
        ),
    pageBuilder: (context, animation, secondaryAnimation) => Stack(
      children: [
        Positioned(
          left: left.toDouble(),
          top: top.toDouble(),
          width: menuWidth.toDouble(),
          child: Material(
            color: EditorShellStyle.colorsOf(context).floating,
            textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: EditorMenuStyle.fontSize,
              height: 1.3,
              color: EditorShellStyle.colorsOf(context).text,
            ),
            elevation: 16,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditorMenuStyle.radius),
              side: BorderSide(
                color: EditorShellStyle.colorsOf(context).border,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: availableHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  vertical: EditorMenuStyle.verticalInset,
                ),
                child: Semantics(
                  role: SemanticsRole.menu,
                  explicitChildNodes: true,
                  child: ListBody(children: items),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

final class EditorMenuButton<T> extends StatelessWidget {
  const EditorMenuButton({
    required this.child,
    required this.itemBuilder,
    required this.onSelected,
    this.tooltip,
    this.width = EditorMenuStyle.width,
    this.onOpened,
    this.onClosed,
    super.key,
  });

  final Widget child;
  final PopupMenuItemBuilder<T> itemBuilder;
  final ValueChanged<T> onSelected;
  final String? tooltip;
  final double width;
  final VoidCallback? onOpened;
  final VoidCallback? onClosed;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject();
    if (box is! RenderBox) return;
    final anchor = box.localToGlobal(Offset(0, box.size.height + 4));
    onOpened?.call();
    final result = await showEditorMenu<T>(
      context: context,
      anchor: anchor,
      items: itemBuilder(context),
      width: width,
    );
    if (!context.mounted) return;
    onClosed?.call();
    if (result != null) onSelected(result);
  }

  @override
  Widget build(BuildContext context) {
    final trigger = InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(8),
      child: child,
    );
    return tooltip == null
        ? trigger
        : Tooltip(message: tooltip!, child: trigger);
  }
}

/// A property editor attached to the inspector, anchored to the same floating
/// surface as menus and kept above the keyboard on narrow screens.
Future<void> showEditorPropertyPanel({
  required BuildContext context,
  required Rect trigger,
  required WidgetBuilder builder,
}) => showGeneralDialog<void>(
  context: context,
  useRootNavigator: false,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: Colors.transparent,
  transitionDuration: EditorShellStyle.menuMotion(context),
  transitionBuilder: (context, animation, secondaryAnimation, child) =>
      FadeTransition(opacity: animation, child: child),
  pageBuilder: (context, animation, secondaryAnimation) {
    final media = MediaQuery.of(context);
    const gap = EditorMenuStyle.safeInset;
    final leftEdge = media.padding.left + gap;
    final rightEdge = media.size.width - media.padding.right - gap;
    final topEdge = media.padding.top + gap;
    final bottomEdge =
        media.size.height -
        math.max(media.padding.bottom, media.viewInsets.bottom) -
        gap;
    final width = math.min(320.0, math.max(1.0, rightEdge - leftEdge));
    final height = math.min(490.0, math.max(1.0, bottomEdge - topEdge));
    final besideInspector =
        media.size.width >= 900 && trigger.left - gap - width >= leftEdge;
    final left = besideInspector
        ? trigger.left - gap - width
        : leftEdge + (rightEdge - leftEdge - width) / 2;
    final top = besideInspector
        ? trigger.top.clamp(topEdge, math.max(topEdge, bottomEdge - height))
        : math.max(topEdge, bottomEdge - height);
    final colors = EditorShellStyle.colorsOf(context);
    return Stack(
      children: [
        Positioned(
          left: left,
          top: top.toDouble(),
          width: width,
          child: Material(
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: .45),
            color: colors.floating,
            textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.text,
              fontSize: EditorControlStyle.fontSize,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditorMenuStyle.radius),
              side: BorderSide(color: colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: height),
              child: builder(context),
            ),
          ),
        ),
      ],
    );
  },
);
