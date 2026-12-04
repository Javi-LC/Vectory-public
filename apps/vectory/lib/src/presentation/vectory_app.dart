import 'package:flutter/material.dart';

import '../application/editor_controller.dart';
import '../application/fill_library_controller.dart';
import 'editor_screen.dart';
import 'editor_shell_style.dart';

final class VectoryApp extends StatelessWidget {
  const VectoryApp({
    super.key,
    this.controller,
    this.fillLibrary,
    this.startupWarning,
    this.accentColor = const Color(0xff2988e5),
    this.panelColors = const EditorPanelColors(),
  });

  final EditorController? controller;
  final FillLibraryController? fillLibrary;
  final String? startupWarning;
  final Color accentColor;
  final EditorPanelColors panelColors;

  @override
  Widget build(BuildContext context) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: accentColor,
          brightness: Brightness.dark,
        ).copyWith(
          primary: accentColor,
          onPrimary: accentColor.computeLuminance() > .35
              ? Colors.black
              : Colors.white,
        );
    return MaterialApp(
      title: 'Vectory',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: false,
      ),
      theme: ThemeData(
        fontFamily: 'Inter',
        colorScheme: colorScheme,
        extensions: [panelColors],
        splashFactory: NoSplash.splashFactory,
        hoverColor: panelColors.hover.withValues(alpha: .5),
        scaffoldBackgroundColor: panelColors.canvas,
        iconTheme: IconThemeData(color: panelColors.muted),
        appBarTheme: AppBarTheme(
          backgroundColor: panelColors.floating,
          surfaceTintColor: Colors.transparent,
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: panelColors.floating,
          textStyle: TextStyle(
            color: panelColors.text,
            fontSize: EditorMenuStyle.fontSize,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditorMenuStyle.radius),
            side: BorderSide(color: panelColors.border),
          ),
        ),
        tooltipTheme: TooltipThemeData(
          waitDuration: const Duration(milliseconds: 550),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: panelColors.floating,
            border: Border.all(color: panelColors.border),
            borderRadius: BorderRadius.circular(9),
          ),
          textStyle: TextStyle(color: panelColors.text, fontSize: 11),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
        useMaterial3: true,
      ),
      home: EditorScreen(
        controller: controller,
        fillLibrary: fillLibrary,
        startupWarning: startupWarning,
      ),
    );
  }
}
