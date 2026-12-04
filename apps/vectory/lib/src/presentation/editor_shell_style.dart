import 'package:flutter/material.dart';

/// Reusable editor chrome values; document colors remain in the document.
abstract final class EditorShellStyle {
  static const canvas = Color(0xff111113);
  static const panel = Color(0xff1b1b1e);
  static const toolbar = Color(0xff202023);
  static const border = Color(0xff303034);
  static const muted = Color(0xff9999a2);
  static const layersWidth = 288.0;
  static const minLayersWidth = 248.0;
  static const maxLayersWidth = 360.0;
  static const inspectorWidth = 318.0;

  static EditorPanelColors colorsOf(BuildContext context) =>
      Theme.of(context).extension<EditorPanelColors>() ??
      const EditorPanelColors();

  static Duration quickMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 140);

  static Duration motion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 240);

  static Duration menuMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);
}

/// Dimensions lifted from the approved Lab layer tree, not a new layout.
abstract final class EditorLayerStyle {
  static const rowHeight = 43.0;
  static const indent = 21.0;
  static const rowRadius = 12.0;
  static const iconSize = 18.0;
  static const fontSize = 13.5;
}

/// Shared layout for property fields and tool controls. No document geometry.
abstract final class EditorControlStyle {
  static const rowGap = 8.0;
  static const propertyLabelWidth = 80.0;
  static const smallGap = 6.0;
  static const labelGap = 12.0;
  static const compactFieldHeight = 29.0;
  static const fieldHeight = 44.0;
  static const inlineFieldHeight = 42.0;
  static const fieldRadius = 7.0;
  static const buttonRadius = 6.0;
  static const buttonExtent = 40.0;
  static const touchButtonExtent = 44.0;
  static const presetHeight = 30.0;
  static const iconSize = 18.0;
  static const fontSize = 13.0;
  static const compactFontSize = 12.0;
  static const labelFontSize = 9.5;
  static const sliderTrackHeight = 3.0;
  static const sliderThumbRadius = 6.0;
  static const sliderOverlayRadius = 14.0;
  static const scrollPixelsPerStep = 20.0;

  static bool touchOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 900;
  static double buttonExtentOf(BuildContext context) =>
      touchOf(context) ? touchButtonExtent : buttonExtent;
  static double groupWidthOf(BuildContext context, int slots) =>
      buttonExtentOf(context) * slots;
}

/// All application menus use the same rows, insets and floating surface.
abstract final class EditorMenuStyle {
  static const width = 252.0;
  static const compactWidth = 205.0;
  static const rowHeight = 44.0;
  static const horizontalInset = 12.0;
  static const verticalInset = 6.0;
  static const safeInset = 8.0;
  static const radius = 14.0;
  static const fontSize = 13.0;
}

/// Semantic presentation tokens. A theme may override them without touching
/// document colors, properties or commands.
final class EditorPanelColors extends ThemeExtension<EditorPanelColors> {
  const EditorPanelColors({
    this.canvas = EditorShellStyle.canvas,
    this.panel = EditorShellStyle.panel,
    this.floating = EditorShellStyle.toolbar,
    this.control = const Color(0xff252528),
    this.hover = const Color(0xff303035),
    this.border = EditorShellStyle.border,
    this.text = const Color(0xffeeeeef),
    this.muted = EditorShellStyle.muted,
    this.danger = const Color(0xffef9a9a),
  });

  final Color canvas;
  final Color panel;
  final Color floating;
  final Color control;
  final Color hover;
  final Color border;
  final Color text;
  final Color muted;
  final Color danger;
  Color get inspector => Color.lerp(panel, canvas, .3)!;
  Color get pad => Color.lerp(floating, control, .5)!;

  @override
  EditorPanelColors copyWith({
    Color? canvas,
    Color? panel,
    Color? floating,
    Color? control,
    Color? hover,
    Color? border,
    Color? text,
    Color? muted,
    Color? danger,
  }) => EditorPanelColors(
    canvas: canvas ?? this.canvas,
    panel: panel ?? this.panel,
    floating: floating ?? this.floating,
    control: control ?? this.control,
    hover: hover ?? this.hover,
    border: border ?? this.border,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    danger: danger ?? this.danger,
  );

  @override
  EditorPanelColors lerp(EditorPanelColors? other, double t) {
    if (other == null) return this;
    Color blend(Color from, Color to) => Color.lerp(from, to, t)!;
    return EditorPanelColors(
      canvas: blend(canvas, other.canvas),
      panel: blend(panel, other.panel),
      floating: blend(floating, other.floating),
      control: blend(control, other.control),
      hover: blend(hover, other.hover),
      border: blend(border, other.border),
      text: blend(text, other.text),
      muted: blend(muted, other.muted),
      danger: blend(danger, other.danger),
    );
  }
}
