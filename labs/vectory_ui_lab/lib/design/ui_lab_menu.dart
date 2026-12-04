import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;

import 'ui_lab_design.dart';

/// A full-size popup that only fades; Flutter's stock popup reveals its height.
/// Kept independent of menu contents so editor and library menus share motion.
Future<T?> showUiLabFadeMenu<T>({
  required BuildContext context,
  required Offset anchor,
  required List<PopupMenuEntry<T>> items,
  required BoxConstraints constraints,
  Color? color,
  ShapeBorder? shape,
  EdgeInsets padding = const EdgeInsets.symmetric(vertical: 6),
}) {
  if (items.isEmpty) return Future<T?>.value();
  final screen = MediaQuery.sizeOf(context);
  final safe = MediaQuery.paddingOf(context);
  final maxWidth = math.max(1.0, screen.width - 16);
  final width = constraints.maxWidth.clamp(1.0, maxWidth);
  final menuHeight = items.fold<double>(
    padding.vertical,
    (height, item) => height + item.height,
  );
  final availableHeight = math.max(1.0, screen.height - safe.vertical - 16);
  final height = math.min(menuHeight, availableHeight);
  final left = anchor.dx.clamp(8.0, math.max(8.0, screen.width - width - 8));
  final top = anchor.dy + height > screen.height - safe.bottom - 8
      ? (anchor.dy - height).clamp(
          safe.top + 8,
          math.max(safe.top + 8, screen.height - safe.bottom - height - 8),
        )
      : anchor.dy.clamp(
          safe.top + 8,
          math.max(safe.top + 8, screen.height - safe.bottom - height - 8),
        );
  final colors = context.uiColors;
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: false,
    requestFocus: true,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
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
    pageBuilder: (context, animation, secondaryAnimation) => Stack(
      children: [
        Positioned(
          left: left.toDouble(),
          top: top.toDouble(),
          width: width,
          child: Material(
            color: color ?? colors.menu,
            elevation: 16,
            shape:
                shape ??
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                  side: BorderSide(color: colors.menuBorder),
                ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: availableHeight),
              child: SingleChildScrollView(
                padding: padding,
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

/// Drop-in trigger for the Lab's fade-only popup menus.
class UiLabFadeMenuButton<T> extends StatelessWidget {
  const UiLabFadeMenuButton({
    super.key,
    required this.child,
    required this.itemBuilder,
    required this.onSelected,
    required this.constraints,
    this.tooltip,
    this.position = PopupMenuPosition.over,
    this.offset = Offset.zero,
    this.onOpened,
    this.onCanceled,
  });

  final Widget child;
  final PopupMenuItemBuilder<T> itemBuilder;
  final ValueChanged<T> onSelected;
  final BoxConstraints constraints;
  final String? tooltip;
  final PopupMenuPosition position;
  final Offset offset;
  final VoidCallback? onOpened;
  final VoidCallback? onCanceled;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject();
    if (box is! RenderBox) return;
    final origin = box.localToGlobal(Offset.zero);
    final anchor =
        origin +
        Offset(
          offset.dx,
          (position == PopupMenuPosition.under ? box.size.height : 0) +
              offset.dy,
        );
    onOpened?.call();
    final result = await showUiLabFadeMenu<T>(
      context: context,
      anchor: anchor,
      items: itemBuilder(context),
      constraints: constraints,
    );
    if (!context.mounted) return;
    if (result == null) {
      onCanceled?.call();
    } else {
      onSelected(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trigger = InkWell(
      onTap: () => _open(context),
      mouseCursor: SystemMouseCursors.click,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      child: child,
    );
    return tooltip == null
        ? trigger
        : Tooltip(message: tooltip!, child: trigger);
  }
}
