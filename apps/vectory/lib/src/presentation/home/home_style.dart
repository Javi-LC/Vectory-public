import 'package:flutter/material.dart';

import '../editor_shell_style.dart';
import '../editor_menu.dart';

/// Semantic mapping, isolated from widgets so a theme/redesign changes one place.
final class HomeColors {
  HomeColors(BuildContext context)
    : palette = EditorShellStyle.colorsOf(context),
      scheme = Theme.of(context).colorScheme;
  final EditorPanelColors palette;
  final ColorScheme scheme;
  Color get canvas => palette.canvas;
  Color get panel => palette.panel;
  Color get floating => palette.floating;
  Color get menu => palette.control;
  Color get menuBorder => Color.lerp(palette.border, palette.text, .09)!;
  Color get divider => Color.lerp(palette.panel, palette.text, .10)!;
  Color get hover => palette.hover;
  Color get textPrimary => palette.text;
  Color get textSecondary => Color.lerp(palette.text, palette.muted, .43)!;
  Color get accent => scheme.primary;
  Color get onAccent => scheme.onPrimary;
}

extension HomeStyleContext on BuildContext {
  HomeColors get homeColors => HomeColors(this);
  Duration homeMotion(Duration value) =>
      MediaQuery.disableAnimationsOf(this) ? Duration.zero : value;
  Duration get homeQuickMotion => homeMotion(HomeMotion.quick);
}

abstract final class HomeMotion {
  static const quick = Duration(milliseconds: 160);
  static const content = Duration(milliseconds: 150);
  static const panel = Duration(milliseconds: 210);
  static const drawer = Duration(milliseconds: 250);
  static const menu = Duration(milliseconds: 220);
  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const menuFade = Curves.easeInOutCubic;
}

class HomeFadeMenuButton<T> extends StatelessWidget {
  const HomeFadeMenuButton({
    super.key,
    required this.child,
    required this.itemBuilder,
    required this.onSelected,
    required this.constraints,
    this.tooltip,
    this.position = PopupMenuPosition.under,
    this.offset = Offset.zero,
  });
  final Widget child;
  final PopupMenuItemBuilder<T> itemBuilder;
  final ValueChanged<T> onSelected;
  final BoxConstraints constraints;
  final String? tooltip;
  final PopupMenuPosition position;
  final Offset offset;
  @override
  Widget build(BuildContext context) => EditorMenuButton<T>(
    width: constraints.maxWidth,
    itemBuilder: itemBuilder,
    onSelected: onSelected,
    tooltip: tooltip,
    child: child,
  );
}
