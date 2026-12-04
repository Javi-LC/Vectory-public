import 'package:flutter/material.dart';

/// Preferences for the editor chrome. Document colors are independent of this.
@immutable
class UiLabPreferences {
  const UiLabPreferences({
    this.themeId = 'vectory.dark',
    this.accentOverride,
    this.reduceMotion = false,
  });

  final String themeId;
  final Color? accentOverride;
  final bool reduceMotion;

  UiLabPreferences copyWith({
    String? themeId,
    Color? accentOverride,
    bool clearAccentOverride = false,
    bool? reduceMotion,
  }) => UiLabPreferences(
    themeId: themeId ?? this.themeId,
    accentOverride: clearAccentOverride
        ? null
        : accentOverride ?? this.accentOverride,
    reduceMotion: reduceMotion ?? this.reduceMotion,
  );
}

class UiLabSettingsController extends ChangeNotifier {
  UiLabSettingsController([UiLabPreferences initial = const UiLabPreferences()])
    : _preferences = initial;

  UiLabPreferences _preferences;
  UiLabPreferences get preferences => _preferences;

  void update(UiLabPreferences next) {
    if (next.themeId == _preferences.themeId &&
        next.accentOverride == _preferences.accentOverride &&
        next.reduceMotion == _preferences.reduceMotion) {
      return;
    }
    _preferences = next;
    notifyListeners();
  }
}

/// Immutable data only. A future theme importer can validate and register packs.
@immutable
class UiLabThemePack {
  const UiLabThemePack({
    required this.id,
    required this.name,
    required this.brightness,
    required this.canvas,
    required this.panel,
    required this.floating,
    required this.menu,
    required this.menuBorder,
    required this.hover,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
  });

  final String id;
  final String name;
  final Brightness brightness;
  final Color canvas;
  final Color panel;
  final Color floating;
  final Color menu;
  final Color menuBorder;
  final Color hover;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;

  static const dark = UiLabThemePack(
    id: 'vectory.dark',
    name: 'Oscuro',
    brightness: Brightness.dark,
    canvas: Color(0xff111113),
    panel: Color(0xff1b1b1e),
    floating: Color(0xff202023),
    menu: Color(0xff242426),
    menuBorder: Color(0xff414146),
    hover: Color(0xff303034),
    textPrimary: Color(0xffeeeeef),
    textSecondary: Color(0xffc9c9d0),
    accent: Color(0xff2988e5),
  );
}

/// Namespaced IDs prevent collisions when packs are added later.
class UiLabThemeCatalog {
  UiLabThemeCatalog([Iterable<UiLabThemePack> extra = const []]) {
    register(UiLabThemePack.dark);
    for (final pack in extra) {
      register(pack);
    }
  }

  final Map<String, UiLabThemePack> _packs = {};

  Iterable<UiLabThemePack> get packs => _packs.values;

  void register(UiLabThemePack pack) {
    if (!RegExp(r'^[a-z][a-z0-9_-]*\.[a-z][a-z0-9_.-]*$').hasMatch(pack.id)) {
      throw ArgumentError.value(pack.id, 'id', 'Use a namespaced theme ID');
    }
    if (_packs.containsKey(pack.id)) {
      throw ArgumentError.value(pack.id, 'id', 'Theme ID already registered');
    }
    _packs[pack.id] = pack;
  }

  UiLabThemePack resolve(String id) => _packs[id] ?? UiLabThemePack.dark;
}

@immutable
class UiLabColors extends ThemeExtension<UiLabColors> {
  const UiLabColors({
    required this.canvas,
    required this.panel,
    required this.floating,
    required this.menu,
    required this.menuBorder,
    required this.hover,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.accentTint,
  });

  final Color canvas;
  final Color panel;
  final Color floating;
  final Color menu;
  final Color menuBorder;
  final Color hover;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color accentTint;

  factory UiLabColors.from(UiLabThemePack pack, UiLabPreferences preferences) {
    final accent = preferences.accentOverride ?? pack.accent;
    return UiLabColors(
      canvas: pack.canvas,
      panel: pack.panel,
      floating: pack.floating,
      menu: pack.menu,
      menuBorder: pack.menuBorder,
      hover: pack.hover,
      textPrimary: pack.textPrimary,
      textSecondary: pack.textSecondary,
      accent: accent,
      onAccent: accent.computeLuminance() > .35
          ? const Color(0xff111113)
          : Colors.white,
      accentSoft: Color.lerp(accent, pack.textPrimary, .4)!,
      accentTint: Color.lerp(pack.floating, accent, .22)!,
    );
  }

  @override
  UiLabColors copyWith({
    Color? canvas,
    Color? panel,
    Color? floating,
    Color? menu,
    Color? menuBorder,
    Color? hover,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? accentTint,
  }) => UiLabColors(
    canvas: canvas ?? this.canvas,
    panel: panel ?? this.panel,
    floating: floating ?? this.floating,
    menu: menu ?? this.menu,
    menuBorder: menuBorder ?? this.menuBorder,
    hover: hover ?? this.hover,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    accentSoft: accentSoft ?? this.accentSoft,
    accentTint: accentTint ?? this.accentTint,
  );

  @override
  UiLabColors lerp(ThemeExtension<UiLabColors>? other, double t) {
    if (other is! UiLabColors) return this;
    Color blend(Color a, Color b) => Color.lerp(a, b, t)!;
    return UiLabColors(
      canvas: blend(canvas, other.canvas),
      panel: blend(panel, other.panel),
      floating: blend(floating, other.floating),
      menu: blend(menu, other.menu),
      menuBorder: blend(menuBorder, other.menuBorder),
      hover: blend(hover, other.hover),
      textPrimary: blend(textPrimary, other.textPrimary),
      textSecondary: blend(textSecondary, other.textSecondary),
      accent: blend(accent, other.accent),
      onAccent: blend(onAccent, other.onAccent),
      accentSoft: blend(accentSoft, other.accentSoft),
      accentTint: blend(accentTint, other.accentTint),
    );
  }
}

extension UiLabDesignContext on BuildContext {
  UiLabColors get uiColors => Theme.of(this).extension<UiLabColors>()!;
  Duration uiMotion(Duration duration) =>
      MediaQuery.disableAnimationsOf(this) || UiLabMotion.of(this).reduceMotion
      ? Duration.zero
      : duration;

  Duration get uiQuickMotion => uiMotion(UiLabMotionTiming.quick);
}

/// Shared motion rhythm for the Lab, kept independent of any specific screen.
abstract final class UiLabMotionTiming {
  static const quick = Duration(milliseconds: 160);
  static const content = Duration(milliseconds: 150);
  static const panel = Duration(milliseconds: 210);
  static const drawer = Duration(milliseconds: 250);
  static const menu = Duration(milliseconds: 220);
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve menuFade = Curves.easeInOutCubic;
}

/// Cross-fades large views in place, without moving the editor canvas.
class UiLabContentTransition extends StatelessWidget {
  const UiLabContentTransition({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.uiMotion(UiLabMotionTiming.content),
    switchInCurve: UiLabMotionTiming.enter,
    switchOutCurve: UiLabMotionTiming.exit,
    layoutBuilder: (currentChild, previousChildren) => Stack(
      fit: StackFit.expand,
      children: [...previousChildren, ?currentChild],
    ),
    transitionBuilder: (child, animation) =>
        FadeTransition(opacity: animation, child: child),
    child: child,
  );
}

class UiLabMotion extends InheritedWidget {
  const UiLabMotion({
    super.key,
    required this.reduceMotion,
    required super.child,
  });

  final bool reduceMotion;

  static UiLabMotion of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UiLabMotion>()!;

  @override
  bool updateShouldNotify(UiLabMotion oldWidget) =>
      oldWidget.reduceMotion != reduceMotion;
}

ThemeData buildUiLabTheme(UiLabThemePack pack, UiLabPreferences preferences) {
  final colors = UiLabColors.from(pack, preferences);
  return ThemeData(
    brightness: pack.brightness,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: colors.canvas,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: pack.brightness,
    ),
    extensions: [colors],
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 600),
      showDuration: const Duration(seconds: 2),
      preferBelow: true,
      verticalOffset: 10,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: TextStyle(
        color: colors.textSecondary,
        fontFamily: 'Inter',
        fontSize: 12,
      ),
      decoration: BoxDecoration(
        color: colors.menu,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.menuBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: colors.menuBorder),
      ),
    ),
  );
}
