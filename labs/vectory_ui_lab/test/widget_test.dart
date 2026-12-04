// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vectory_ui_lab/main.dart';
import 'package:vectory_ui_lab/home_page.dart';
import 'package:vectory_ui_lab/design/ui_lab_design.dart';
import 'package:vectory_ui_lab/design/ui_lab_settings_dialog.dart';

void main() {
  testWidgets('registered theme and settings section can be added', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const themePack = UiLabThemePack(
      id: 'example.midnight',
      name: 'Medianoche',
      brightness: Brightness.dark,
      canvas: Color(0xff101018),
      panel: Color(0xff20202a),
      floating: Color(0xff282832),
      menu: Color(0xff30303a),
      menuBorder: Color(0xff454550),
      hover: Color(0xff383844),
      textPrimary: Colors.white,
      textSecondary: Color(0xffc6c6d0),
      accent: Color(0xff32a8a0),
    );
    final settings = UiLabSettingsController(
      const UiLabPreferences(themeId: 'example.midnight'),
    );
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      LayersUiLab(
        settingsController: settings,
        themeCatalog: UiLabThemeCatalog([themePack]),
        settingsCatalog: UiLabSettingsCatalog([
          const UiLabSettingsSection(
            id: 'example.extra',
            title: 'Sección extra',
            builder: _testExtraSettings,
          ),
        ]),
      ),
    );

    await tester.tap(find.byTooltip('Personalización'));
    await tester.pumpAndSettle();
    expect(find.text('Sección extra'), findsOneWidget);
    expect(find.text('32A8A0'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Sección extra')))
          .extension<UiLabColors>()!
          .menu,
      themePack.menu,
    );
  });

  testWidgets('accent preference updates interface theme', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final settings = UiLabSettingsController();
    addTearDown(settings.dispose);
    await tester.pumpWidget(LayersUiLab(settingsController: settings));

    final initialTheme = Theme.of(
      tester.element(find.byTooltip('Personalización')),
    );
    expect(
      initialTheme.extension<UiLabColors>()!.accent,
      const Color(0xff2988e5),
    );
    expect(
      initialTheme.tooltipTheme.waitDuration,
      const Duration(milliseconds: 600),
    );

    await tester.tap(find.byTooltip('Personalización'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('ui-lab-settings-dialog')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Acento 2988E5'));
    await tester.pumpAndSettle();

    expect(settings.preferences.accentOverride, const Color(0xff2988e5));
    final theme = Theme.of(
      tester.element(find.byKey(const ValueKey('ui-lab-settings-dialog'))),
    );
    expect(theme.extension<UiLabColors>()!.accent, const Color(0xff2988e5));
    await tester.tap(find.text('Reducir movimiento'));
    await tester.pumpAndSettle();
    expect(settings.preferences.reduceMotion, isTrue);
    expect(
      MediaQuery.disableAnimationsOf(
        tester.element(find.byKey(const ValueKey('ui-lab-settings-dialog'))),
      ),
      isTrue,
    );
  });

  testWidgets('Home filters folders and creates a custom project', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    expect(find.text('Espacio de trabajo'), findsOneWidget);
    expect(find.byType(Scrollbar), findsNothing);
    expect(find.byType(RawScrollbar), findsNothing);

    expect(find.byKey(const ValueKey('home-all-projects')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-new-folder')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-templates-card-editorial')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('home-components-card-button')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('home-create-project')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-create-project-face')),
      findsOneWidget,
    );
    final createFace = find.byKey(const ValueKey('home-create-project-face'));
    final createDecoration =
        tester.widget<AnimatedContainer>(createFace).decoration!
            as BoxDecoration;
    expect(createDecoration.color, tester.element(createFace).uiColors.accent);
    expect(createDecoration.border, isNull);
    expect(createDecoration.boxShadow, isNull);
    expect(find.byKey(const ValueKey('home-search')), findsOneWidget);
    final explorerBar = find.byKey(const ValueKey('home-explorer-bar'));
    expect(explorerBar, findsOneWidget);
    final barDecoration =
        tester.widget<Container>(explorerBar).decoration! as BoxDecoration;
    expect(barDecoration.border, isNull);
    expect(
      find.descendant(
        of: explorerBar,
        matching: find.byKey(const ValueKey('home-search')),
      ),
      findsNothing,
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('home-search'))).dy,
      greaterThan(tester.getBottomLeft(explorerBar).dy),
    );
    expect(
      tester.getTopRight(find.byKey(const ValueKey('home-search'))).dx,
      closeTo(tester.getTopRight(explorerBar).dx, 0.01),
    );
    expect(find.byKey(const ValueKey('home-breadcrumbs')), findsNothing);
    expect(find.byKey(const ValueKey('home-location')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-nav-home')),
        matching: find.byKey(const ValueKey('home-breadcrumb-house')),
      ),
      findsOneWidget,
    );
    expect(
      tester
              .getTopLeft(find.byKey(const ValueKey('home-breadcrumb-house')))
              .dx -
          tester.getTopLeft(explorerBar).dx,
      greaterThanOrEqualTo(22),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('home-location'))).height,
      tester.getSize(find.byKey(const ValueKey('home-search'))).height,
    );
    await tester.tap(find.byKey(const ValueKey('home-folder-brand')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-project-landing')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-project-social-post')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('home-all-projects')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-project-social-post')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-folder-brand')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pumpAndSettle();
    final createOption = find.byKey(const ValueKey('home-create-custom'));
    expect(
      tester
          .getSize(find.byKey(const ValueKey('home-create-menu-content')))
          .width,
      closeTo(252, 1),
    );
    expect(
      tester
              .getTopLeft(
                find.descendant(
                  of: createOption,
                  matching: find.byIcon(Icons.add_rounded),
                ),
              )
              .dx -
          tester.getTopLeft(createOption).dx,
      closeTo(15, 1),
    );
    await tester.tap(find.byKey(const ValueKey('home-create-custom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-create-form')), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const ValueKey('home-create-menu-content')))
          .width,
      closeTo(296, 1),
    );
    expect(find.byType(Dialog), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-confirm-create')));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un nombre para el proyecto.'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-create-form')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('home-field-Nombre')),
      'Mi lienzo',
    );
    await tester.enterText(
      find.byKey(const ValueKey('home-field-Ancho · px')),
      '0',
    );
    await tester.tap(find.byKey(const ValueKey('home-confirm-create')));
    await tester.pumpAndSettle();
    expect(
      find.text('El tamaño debe estar entre 1 y 16 384 px.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('home-field-Ancho · px')),
      '800',
    );
    await tester.enterText(
      find.byKey(const ValueKey('home-field-Alto · px')),
      '600',
    );
    await tester.tap(find.byKey(const ValueKey('home-confirm-create')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-tab-Mi lienzo')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-folder-brand')));
    await tester.pumpAndSettle();
    expect(find.text('Mi lienzo'), findsWidgets);
  });

  testWidgets('Switching tabs fades content without delaying selection', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('document-tab-Landing page')));
    await tester.pump();
    expect(find.byKey(const ValueKey('workspace-home')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('workspace-Landing page')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('workspace-home')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('document-tab-Brand board')));
    await tester.pump();
    expect(find.byKey(const ValueKey('workspace-Brand board')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('workspace-Landing page')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Popup opens at full height and fades in place', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('home-sort-button')));
    await tester.pump();
    final option = find.byKey(const ValueKey('home-sort-name'));
    expect(option, findsOneWidget);
    expect(tester.getSize(option).height, closeTo(43, 1));
    final menuFade = find.ancestor(
      of: option,
      matching: find.byType(FadeTransition),
    );
    expect(menuFade, findsWidgets);
    expect(
      tester.widget<FadeTransition>(menuFade.first).opacity.value,
      lessThan(1),
    );
    await tester.pump(const Duration(milliseconds: 110));
    expect(
      tester.widget<FadeTransition>(menuFade.first).opacity.value,
      inInclusiveRange(.25, .75),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(option).height, closeTo(43, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create dropdown fades in without changing its height', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pump();
    final content = find.byKey(const ValueKey('home-create-menu-content'));
    final fullHeight = tester.getSize(content).height;
    expect(fullHeight, greaterThan(100));

    await tester.pump(const Duration(milliseconds: 110));
    final opacity = tester.widgetList<Opacity>(
      find.ancestor(of: content, matching: find.byType(Opacity)),
    );
    expect(
      opacity.any((widget) => widget.opacity > .25 && widget.opacity < .75),
      isTrue,
    );
    expect(tester.getSize(content).height, closeTo(fullHeight, 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pump();
    final reopenedOpacity = tester.widgetList<Opacity>(
      find.ancestor(of: content, matching: find.byType(Opacity)),
    );
    expect(
      reopenedOpacity.any((widget) => widget.opacity < 1),
      isTrue,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reduced motion removes workspace transition', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final settings = UiLabSettingsController(
      const UiLabPreferences(reduceMotion: true),
    );
    addTearDown(settings.dispose);
    await tester.pumpWidget(LayersUiLab(settingsController: settings));

    await tester.tap(find.byKey(const ValueKey('document-tab-Landing page')));
    await tester.pump();
    expect(find.byKey(const ValueKey('workspace-home')), findsNothing);
    expect(
      find.byKey(const ValueKey('workspace-Landing page')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Folder content stays at the top on a tall desktop window', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(2000, 1152));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final workspaceScroll = find.byKey(const ValueKey('home-workspace-scroll'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-explorer-bar')),
        matching: find.byKey(const ValueKey('home-search')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('home-recent-list')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('home-page-title'))).dy,
      lessThan(tester.getTopLeft(workspaceScroll).dy + 60),
    );
    await tester.drag(workspaceScroll, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-folder-brand')));
    await tester.pumpAndSettle();

    final folderScroll = find.byKey(const ValueKey('home-folder-scroll-brand'));
    expect(folderScroll, findsOneWidget);
    expect(find.byKey(const ValueKey('home-recent-list')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('home-page-title'))).data,
      'Espacio de trabajo',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-location')),
        matching: find.text('Marca'),
      ),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('home-page-title'))).dy,
      lessThan(tester.getTopLeft(folderScroll).dy + 60),
    );
  });

  testWidgets('Home presets open a project and mobile tree stays available', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    expect(find.byKey(const ValueKey('home-open-tree')), findsOneWidget);
    expect(
      tester.getTopRight(find.byKey(const ValueKey('home-search'))).dx,
      closeTo(
        tester.getTopRight(find.byKey(const ValueKey('home-explorer-bar'))).dx,
        0.01,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('home-open-tree')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-close-tree')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-close-tree')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-close-tree')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-open-tree')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-folder-social')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-folder-social')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-project-social-post')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-create-preset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-preset-Publicación')));
    await tester.pumpAndSettle();
    expect(find.text('UI LAB  /  PUBLICACIÓN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile navigation closes when the window becomes wide', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('home-open-tree')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-close-tree')), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(1000, 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-close-tree')), findsNothing);
    expect(find.byKey(const ValueKey('home-open-tree')), findsNothing);

    await tester.binding.setSurfaceSize(const Size(390, 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-close-tree')), findsNothing);
    expect(find.byKey(const ValueKey('home-open-tree')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile navigation slides in and out', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final sidebar = find.byKey(const ValueKey('home-sidebar'));
    await tester.tap(find.byKey(const ValueKey('home-open-tree')));
    await tester.pump();
    final startX = tester.getTopLeft(sidebar).dx;
    expect(startX, lessThan(0));

    await tester.pump(const Duration(milliseconds: 100));
    final openingX = tester.getTopLeft(sidebar).dx;
    expect(openingX, greaterThan(startX));
    expect(openingX, lessThan(52));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(sidebar).dx, closeTo(52, 1));

    await tester.tap(find.byKey(const ValueKey('home-close-tree')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(sidebar).dx, lessThan(52));
    await tester.pumpAndSettle();
    expect(sidebar, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile navigation opens immediately with reduced motion', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final settings = UiLabSettingsController(
      const UiLabPreferences(reduceMotion: true),
    );
    addTearDown(settings.dispose);
    await tester.pumpWidget(LayersUiLab(settingsController: settings));

    await tester.tap(find.byKey(const ValueKey('home-open-tree')));
    await tester.pump();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('home-sidebar'))).dx,
      closeTo(52, 1),
    );
    await tester.tap(find.byKey(const ValueKey('home-close-tree')));
    await tester.pump();
    expect(find.byKey(const ValueKey('home-sidebar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create dropdown changes views without opening a dialog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-create-custom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-create-form')), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('home-create-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-create-custom')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-import-project')));
    await tester.pumpAndSettle();
    expect(find.textContaining('La importación llegará'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-create-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-create-preset')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-preset-Publicación')),
      findsOneWidget,
    );
    expect(find.byType(Dialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('home-page-title')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-preset-Publicación')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-create-project')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-create-custom')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Project and folder lists fit a narrow screen by scrolling', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('home-view-list')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-list-table-folders')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('home-list-table-projects')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explorer cards fill rows without oversized project tiles', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(690, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final brand = find.byKey(const ValueKey('home-folder-card-brand'));
    final social = find.byKey(const ValueKey('home-folder-card-social'));
    final landing = find.byKey(const ValueKey('home-project-landing'));
    final board = find.byKey(const ValueKey('home-project-brand-board'));
    final post = find.byKey(const ValueKey('home-project-social-post'));
    final recent = find.byKey(const ValueKey('home-recent-project-landing'));
    expect(tester.getTopLeft(brand).dy, tester.getTopLeft(social).dy);
    expect(tester.getTopLeft(landing).dy, tester.getTopLeft(board).dy);
    expect(tester.getTopLeft(board).dy, tester.getTopLeft(post).dy);
    expect(tester.getSize(brand).width, greaterThan(300));
    expect(tester.getSize(landing).width, inInclusiveRange(190, 230));
    expect(tester.getSize(recent).width, 240);
    final recentThumbnail = find.descendant(
      of: recent,
      matching: find.byType(AspectRatio),
    );
    expect(
      find.descendant(
        of: recentThumbnail,
        matching: find.byType(RepaintBoundary),
      ),
      findsNothing,
    );
    final catalogThumbnail = find.descendant(
      of: landing,
      matching: find.byType(AspectRatio),
    );
    expect(
      find.descendant(
        of: catalogThumbnail,
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
    final fade = find.byKey(const ValueKey('home-recent-edge-fade'));
    expect(fade, findsOneWidget);
    expect(tester.widget<ShaderMask>(fade).blendMode, BlendMode.dstIn);

    await tester.binding.setSurfaceSize(const Size(540, 900));
    await tester.pumpAndSettle();
    expect(tester.getSize(brand).width, closeTo(504, 1));
    expect(tester.getTopLeft(brand).dy, lessThan(tester.getTopLeft(social).dy));
    expect(tester.getTopLeft(landing).dy, tester.getTopLeft(board).dy);
    expect(tester.getSize(landing).width, closeTo(244, 1));

    await tester.binding.setSurfaceSize(const Size(390, 900));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(brand).dy, lessThan(tester.getTopLeft(social).dy));
    expect(tester.getTopLeft(landing).dy, tester.getTopLeft(board).dy);
    expect(tester.getSize(brand).width, closeTo(354, 1));
    expect(tester.getSize(landing).width, closeTo(169, 1));
    expect(
      tester
          .widget<AspectRatio>(
            find.descendant(of: landing, matching: find.byType(AspectRatio)),
          )
          .aspectRatio,
      3 / 2,
    );
    expect(
      tester
          .widget<AspectRatio>(
            find.descendant(of: recent, matching: find.byType(AspectRatio)),
          )
          .aspectRatio,
      16 / 9,
    );
    expect(tester.getSize(recent).width, 240);

    await tester.binding.setSurfaceSize(const Size(320, 900));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(landing).dy,
      lessThan(tester.getTopLeft(board).dy),
    );
    expect(tester.getSize(landing).width, closeTo(284, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Recent carousel edge has no remaining vertical line', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1088, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const RepaintBoundary(
        key: ValueKey('home-test-frame'),
        child: LayersUiLab(),
      ),
    );
    await tester.pumpAndSettle();

    final viewport = find.byKey(const ValueKey('home-recent-viewport'));
    final frame = find.byKey(const ValueKey('home-test-frame'));
    final social = find.byKey(
      const ValueKey('home-recent-project-social-post'),
    );
    final viewportRight = tester.getTopRight(viewport).dx;
    expect(tester.getTopLeft(social).dx, lessThan(viewportRight));
    expect(tester.getTopRight(social).dx, greaterThan(viewportRight));
    final viewportTop = tester.getTopLeft(viewport).dy;
    final frameOrigin = tester.getTopLeft(frame);
    final canvas = tester.element(viewport).uiColors.canvas.toARGB32();
    final boundary = tester.renderObject<RenderRepaintBoundary>(viewport);
    final frameBoundary = tester.renderObject<RenderRepaintBoundary>(frame);
    await tester.runAsync(() async {
      for (final ratio in [1.0, 1.25, 1.5]) {
        final image = await boundary.toImage(pixelRatio: ratio);
        final pixels = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(pixels, isNotNull);
        for (final logicalY in [10, 80, 150, 190]) {
          final y = (logicalY * ratio).round();
          for (var distance = 1; distance <= 8; distance++) {
            final offset = (y * image.width + image.width - distance) * 4;
            expect(pixels!.getUint8(offset + 3), 0);
          }
        }
        final fadedPixel =
            ((80 * ratio).round() * image.width +
                image.width -
                (25 * ratio).round()) *
            4;
        expect(pixels!.getUint8(fadedPixel + 3), inInclusiveRange(1, 254));
        image.dispose();

        final fullImage = await frameBoundary.toImage(pixelRatio: ratio);
        final fullPixels = await fullImage.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(fullPixels, isNotNull);
        for (final logicalY in [20, 80, 150]) {
          final y = ((viewportTop + logicalY - frameOrigin.dy) * ratio).round();
          for (var logicalX = -3; logicalX <= 3; logicalX++) {
            final x = ((viewportRight + logicalX - frameOrigin.dx) * ratio)
                .round();
            final offset = (y * fullImage.width + x) * 4;
            expect(
              fullPixels!.getUint8(offset),
              closeTo((canvas >> 16) & 0xff, 2),
            );
            expect(
              fullPixels.getUint8(offset + 1),
              closeTo((canvas >> 8) & 0xff, 2),
            );
            expect(fullPixels.getUint8(offset + 2), closeTo(canvas & 0xff, 2));
          }
        }
        fullImage.dispose();
      }
    });
  });

  testWidgets(
    'Folder previews grow on mobile but keep their normal desktop width',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(590, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = HomeLabController();
      addTearDown(controller.dispose);
      controller.addProject(
        name: 'Marca extra',
        width: 800,
        height: 600,
        folderId: 'brand',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildUiLabTheme(UiLabThemePack.dark, const UiLabPreferences()),
          home: UiLabMotion(
            reduceMotion: false,
            child: Scaffold(
              body: HomePage(controller: controller, onOpenProject: (_) {}),
            ),
          ),
        ),
      );

      final brand = find.byKey(const ValueKey('home-folder-card-brand'));
      expect(tester.getSize(brand).width, greaterThanOrEqualTo(375));
      expect(
        find.byKey(const ValueKey('home-folder-preview-brand-3')),
        findsOneWidget,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      await tester.pumpAndSettle();
      expect(tester.getSize(brand).width, closeTo(322, 1));
      expect(
        find.byKey(const ValueKey('home-folder-preview-brand-3')),
        findsNothing,
      );

      controller.folders.removeWhere((folder) => folder.id != 'brand');
      controller.notifyListeners();
      await tester.pumpAndSettle();
      expect(tester.getSize(brand).width, closeTo(322, 1));
    },
  );

  testWidgets(
    'Folder preview fills tablet rows and limits desktop to one row',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = HomeLabController();
      addTearDown(controller.dispose);
      final extra1 = controller.addFolder('Extra 1');
      final extra2 = controller.addFolder('Extra 2');
      final extra3 = controller.addFolder('Extra 3');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildUiLabTheme(UiLabThemePack.dark, const UiLabPreferences()),
          home: UiLabMotion(
            reduceMotion: false,
            child: Scaffold(
              body: HomePage(controller: controller, onOpenProject: (_) {}),
            ),
          ),
        ),
      );

      expect(
        find.byKey(ValueKey('home-folder-card-${extra1.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('home-folder-card-${extra2.id}')),
        findsNothing,
      );
      final more = find.byKey(const ValueKey('home-folder-show-more'));
      expect(
        tester.getTopLeft(more).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('home-folder-card-brand')))
              .dy,
        ),
      );
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('home-folder-card-${extra3.id}')),
        findsOneWidget,
      );
      final less = find.byKey(const ValueKey('home-folder-show-less'));
      await tester.ensureVisible(less);
      await tester.tap(less);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('home-folder-card-${extra2.id}')),
        findsNothing,
      );

      await tester.binding.setSurfaceSize(const Size(690, 900));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('home-folder-card-${extra2.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('home-folder-card-${extra3.id}')),
        findsNothing,
      );
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('home-folder-card-brand')))
            .dy,
        tester
            .getTopLeft(find.byKey(const ValueKey('home-folder-card-social')))
            .dy,
      );
      expect(
        tester
            .getTopLeft(find.byKey(ValueKey('home-folder-card-${extra1.id}')))
            .dy,
        tester
            .getTopLeft(find.byKey(ValueKey('home-folder-card-${extra2.id}')))
            .dy,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-folder-card-brand')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-folder-card-social')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('home-folder-card-${extra1.id}')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey('home-folder-card-${extra2.id}')),
        findsNothing,
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('home-folder-card-brand')))
            .width,
        lessThanOrEqualTo(322),
      );
      final desktopMore = find.byKey(const ValueKey('home-folder-show-more'));
      await tester.ensureVisible(desktopMore);
      await tester.tap(desktopMore);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('home-folder-card-${extra3.id}')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Home folder chips toggle, list mode and search filter projects',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const LayersUiLab());

      final filterButton = find.byKey(
        const ValueKey('home-folder-filter-button'),
      );
      await tester.ensureVisible(filterButton);
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-folder-filter-search')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('home-filter-brand')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-project-landing')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-project-social-post')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Marca'),
        ),
        findsOneWidget,
      );
      final homeLabel = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Todos los proyectos'),
        ),
      );
      final folderLabel = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Marca'),
        ),
      );
      expect(homeLabel.style?.fontWeight, FontWeight.w600);
      expect(folderLabel.style?.fontWeight, FontWeight.w500);
      expect(
        tester.getTopLeft(filterButton).dx,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('home-search'))).dx,
        ),
      );

      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-filter-brand')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-project-social-post')),
        findsOneWidget,
      );
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('home-folder-filter-search')),
        'Campaña',
      );
      await tester.pumpAndSettle();
      expect(find.text('Redes sociales › Campaña'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('home-filter-campaign')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-project-campaign-cover')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Redes sociales'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Campaña'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-project-social-post')),
        findsNothing,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Redes sociales'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-project-social-post')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('home-view-list')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-list-header-folders')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-list-header-projects')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-list-folder-campaign')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-list-project-social-post')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-list-project-social-post')),
          matching: find.text('1080 × 1080 px'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-list-project-social-post')),
          matching: find.text('hace 2 meses'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-list-folder-campaign')),
          matching: find.text('—'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-list-folder-campaign')),
          matching: find.text('hace 1 mes'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('home-nav-home')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('home-search')),
        'Landing',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-list-project-landing')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-list-project-social-post')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home explorer sections collapse and folder history works', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final folders = find.byKey(const ValueKey('home-toggle-carpetas'));
    final projects = find.byKey(const ValueKey('home-toggle-proyectos'));
    expect(find.text('Carpetas'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-count-carpetas')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-count-proyectos')),
        matching: find.text('6'),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(folders);
    await tester.tap(folders);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-folder-card-brand')), findsNothing);
    await tester.tap(folders);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-folder-card-brand')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-count-proyectos')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-nav-home')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-count-carpetas')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-folder-card-brand')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-count-proyectos')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(projects);
    await tester.tap(projects);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-project-landing')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home creates folders and opens shared item context menus', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    expect(find.text('Crear carpeta'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-new-folder')));
    await tester.pumpAndSettle();
    final newFolderEditor = find.descendant(
      of: find.byKey(const ValueKey('home-rename-tree-folder-folder-1')),
      matching: find.byType(TextField),
    );
    final editor = tester.widget<TextField>(newFolderEditor);
    expect(editor.decoration?.focusedBorder, InputBorder.none);
    expect(editor.style?.decoration, isNot(TextDecoration.underline));
    expect(editor.style?.fontSize, 13);
    expect(editor.style?.fontWeight, FontWeight.w500);
    expect(
      editor.controller?.selection,
      const TextSelection(baseOffset: 0, extentOffset: 13),
    );
    await tester.enterText(newFolderEditor, 'Nueva colección');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Nueva colección'), findsWidgets);

    await tester.tap(
      find.byKey(const ValueKey('home-folder-brand')),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('Nueva subcarpeta'), findsOneWidget);
    expect(find.text('Cambiar nombre'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-item-open')));
    await tester.pumpAndSettle();

    final brandRow = find.byKey(const ValueKey('home-folder-brand'));
    final brandName = find.descendant(
      of: brandRow,
      matching: find.text('Marca'),
    );
    await tester.tap(brandName);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(brandName);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-rename-tree-folder-brand')),
      findsOneWidget,
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('home-rename-tree-folder-brand')),
        matching: find.byType(TextField),
      ),
      'Marca nueva',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Marca nueva'), findsWidgets);

    final project = find.byKey(const ValueKey('home-project-landing'));
    await tester.ensureVisible(project);
    await tester.tap(
      project,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('Duplicar proyecto'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-item-duplicate')));
    await tester.pumpAndSettle();
    expect(find.text('Landing page copia'), findsWidgets);

    final projectName = find.descendant(
      of: project,
      matching: find.text('Landing page'),
    );
    await tester.tap(projectName);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(projectName);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-rename-grid-project-landing')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create folder stays pinned while a long project tree scrolls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = HomeLabController();
    addTearDown(controller.dispose);
    for (var index = 0; index < 28; index++) {
      controller.addProject(name: 'Proyecto $index', width: 800, height: 600);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: buildUiLabTheme(UiLabThemePack.dark, const UiLabPreferences()),
        home: UiLabMotion(
          reduceMotion: false,
          child: Scaffold(
            body: HomePage(controller: controller, onOpenProject: (_) {}),
          ),
        ),
      ),
    );

    final create = find.byKey(const ValueKey('home-new-folder'));
    final all = find.byKey(const ValueKey('home-all-projects'));
    final tree = find.byKey(const ValueKey('home-project-tree-scroll'));
    final fade = find.byKey(const ValueKey('home-project-tree-fade'));
    final pinnedY = tester.getTopLeft(create).dy;
    final pinnedAllY = tester.getTopLeft(all).dy;
    expect(fade, findsOneWidget);
    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: tree, matching: find.byType(Scrollable)),
    );
    await tester.drag(tree, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0));
    expect(tester.getTopLeft(create).dy, pinnedY);
    expect(tester.getTopLeft(all).dy, pinnedAllY);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create folder follows the last row when the tree fits', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final create = find.byKey(const ValueKey('home-new-folder'));
    final lastRow = find.byKey(const ValueKey('home-tree-project-story-ad'));
    expect(create, findsOneWidget);
    expect(lastRow, findsOneWidget);
    expect(find.byKey(const ValueKey('home-project-tree-fade')), findsNothing);
    expect(
      tester.getTopLeft(create).dy,
      closeTo(tester.getBottomLeft(lastRow).dy, 4),
    );
    expect(
      tester.getBottomLeft(create).dy,
      lessThan(
        tester.getBottomLeft(find.byKey(const ValueKey('home-sidebar'))).dy -
            100,
      ),
    );
  });

  testWidgets('Home recent carousel moves by arrow and drag', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final carousel = find.byKey(const ValueKey('home-recent-list'));
    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: carousel, matching: find.byType(Scrollable)),
    );
    expect(scrollable.position.pixels, 0);
    await tester.tap(find.byKey(const ValueKey('home-recent-next')));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0));
    final afterArrow = scrollable.position.pixels;
    await tester.drag(carousel, const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(afterArrow));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home sorting and clear-filters menu update the catalog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.tap(find.byKey(const ValueKey('home-view-list')));
    await tester.pumpAndSettle();
    final sortButton = find.byKey(const ValueKey('home-sort-button'));
    await tester.tap(sortButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-sort-name')));
    await tester.pumpAndSettle();
    await tester.tap(sortButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-sort-ascending')));
    await tester.pumpAndSettle();
    final appIcon = find.byKey(const ValueKey('home-list-project-app-icon'));
    final brandBoard = find.byKey(
      const ValueKey('home-list-project-brand-board'),
    );
    expect(
      tester.getTopLeft(appIcon).dy,
      lessThan(tester.getTopLeft(brandBoard).dy),
    );

    final filterButton = find.byKey(
      const ValueKey('home-folder-filter-button'),
    );
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-filter-brand')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-list-project-social-post')),
      findsNothing,
    );
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-clear-filters')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-list-project-social-post')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('unsaved marker appears after editing a document', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    expect(
      find.byKey(const ValueKey('document-unsaved-Brand board')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('document-unsaved-Landing page')),
      findsNothing,
    );
    await _openLandingPage(tester);
    await tester.tap(find.byTooltip('Crear Rectángulo'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-unsaved-Landing page')),
      findsOneWidget,
    );
  });

  testWidgets('dirty dot shares the close button slot on hover', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final tab = find.byKey(const ValueKey('document-tab-Brand board'));
    final dot = find.byKey(const ValueKey('document-unsaved-Brand board'));
    expect(dot, findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(0, 80));
    await mouse.moveTo(tester.getCenter(tab));
    await tester.pumpAndSettle();
    expect(dot, findsOneWidget);
    expect(find.byTooltip('Cerrar Brand board'), findsNothing);
    await mouse.moveTo(
      tester.getCenter(
        find.byKey(const ValueKey('document-close-slot-Brand board')),
      ),
    );
    await tester.pumpAndSettle();
    expect(dot, findsNothing);
    expect(find.byTooltip('Cerrar Brand board'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(tab));
    await tester.pumpAndSettle();
    expect(dot, findsOneWidget);
    await mouse.removePointer();
  });

  testWidgets('tab context menu duplicates and closes multiple tabs', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    Future<void> openMenu(String name) async {
      await tester.tap(
        find.byKey(ValueKey('document-tab-$name')),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
    }

    await openMenu('Brand board');
    expect(find.text('Cerrar todas las pestañas'), findsOneWidget);
    expect(find.text('Cerrar las demás'), findsOneWidget);
    expect(find.text('Cerrar a la derecha'), findsOneWidget);
    await tester.tap(find.text('Duplicar pestaña'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-tab-Brand board (copia)')),
      findsOneWidget,
    );

    await openMenu('Brand board');
    await tester.tap(find.text('Cerrar a la derecha'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-tab-Brand board (copia)')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('document-tab-Social post')),
      findsNothing,
    );

    await openMenu('Brand board');
    await tester.tap(find.text('Cerrar las demás'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-tab-Landing page')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('document-tab-Brand board')),
      findsOneWidget,
    );

    await openMenu('Brand board');
    await tester.tap(find.text('Cerrar todas las pestañas'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-location')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('document-tab-Brand board')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop tab menu hints match working keyboard shortcuts', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await _openLandingPage(tester);

    await tester.tap(
      find.byKey(const ValueKey('document-tab-Landing page')),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('Duplicar pestaña'), findsOneWidget);
    expect(find.text('Ctrl+Shift+D'), findsOneWidget);
    expect(find.text('Ctrl+W'), findsOneWidget);
    expect(find.text('Ctrl+Alt+W'), findsOneWidget);
    expect(find.text('Alt+Shift+W'), findsOneWidget);
    expect(find.text('Ctrl+Shift+W'), findsOneWidget);
    await tester.tapAt(const Offset(600, 400));
    await tester.pumpAndSettle();

    Future<void> press(
      LogicalKeyboardKey key, {
      bool control = false,
      bool shift = false,
      bool alt = false,
    }) async {
      if (control) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      }
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(key);
      if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.keyD, control: true, shift: true);
    expect(
      find.byKey(const ValueKey('document-tab-Landing page (copia)')),
      findsOneWidget,
    );
    await press(LogicalKeyboardKey.keyW, control: true);
    expect(
      find.byKey(const ValueKey('document-tab-Landing page (copia)')),
      findsNothing,
    );
    await press(LogicalKeyboardKey.keyW, control: true, alt: true);
    expect(
      find.byKey(const ValueKey('document-tab-Brand board')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('document-tab-Landing page')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('document-tab-Social post')),
      findsNothing,
    );
    await press(LogicalKeyboardKey.keyW, control: true, shift: true);
    expect(find.byKey(const ValueKey('home-location')), findsOneWidget);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Home sidebar shows only the selected library', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final projects = find.byKey(const ValueKey('home-section-projects'));
    final templates = find.byKey(const ValueKey('home-section-templates'));
    final components = find.byKey(const ValueKey('home-section-components'));
    expect(projects, findsOneWidget);
    expect(templates, findsNothing);
    expect(components, findsNothing);
    expect(find.byKey(const ValueKey('home-folder-brand')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-rail-templates')));
    await tester.pumpAndSettle();
    expect(projects, findsNothing);
    expect(templates, findsOneWidget);
    expect(components, findsNothing);
    expect(find.byKey(const ValueKey('home-folder-brand')), findsNothing);
    expect(
      find.byKey(const ValueKey('home-templates-folder-Diseño')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('home-templates-item-editorial')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('home-templates-card-editorial')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-rail-components')));
    await tester.pumpAndSettle();
    expect(projects, findsNothing);
    expect(templates, findsNothing);
    expect(components, findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-templates-item-editorial')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('home-components-item-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('home-components-card-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('home-nav-home')));
    await tester.pumpAndSettle();
    expect(projects, findsOneWidget);
    expect(templates, findsNothing);
    expect(components, findsNothing);
    expect(find.byKey(const ValueKey('home-project-landing')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-templates-card-editorial')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('home-components-card-button')),
      findsNothing,
    );

    expect(find.byKey(const ValueKey('home-folder-brand')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home activity rail switches libraries and opens settings', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final projects = find.byKey(const ValueKey('home-rail-projects'));
    final templates = find.byKey(const ValueKey('home-rail-templates'));
    final components = find.byKey(const ValueKey('home-rail-components'));
    final settings = find.byKey(const ValueKey('home-rail-settings'));
    expect(projects, findsOneWidget);
    expect(
      tester.getTopLeft(templates).dy,
      greaterThan(tester.getTopLeft(projects).dy),
    );
    expect(
      tester.getTopLeft(settings).dy,
      greaterThan(tester.getBottomLeft(components).dy),
    );

    await tester.tap(templates);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-templates-item-editorial')),
      findsOneWidget,
    );
    await tester.tap(components);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-components-item-button')),
      findsOneWidget,
    );
    await tester.tap(projects);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-folder-brand')), findsOneWidget);

    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('ui-lab-settings-dialog')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home shows a visual trash preview above settings', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final trash = find.byKey(const ValueKey('home-rail-trash'));
    final settings = find.byKey(const ValueKey('home-rail-settings'));
    expect(trash, findsOneWidget);
    expect(
      tester.getTopLeft(settings).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(trash).dy),
    );

    await tester.tap(trash);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-trash-project-trash-draft')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('home-restore-preview-trash-draft')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-rail-projects')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-project-landing')), findsOneWidget);
  });

  testWidgets('Home project cards keep a 16:9 thumbnail and edit label', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    final landing = find.byKey(const ValueKey('home-project-landing'));
    final brand = find.byKey(const ValueKey('home-project-brand-board'));
    expect(tester.getSize(landing).width, inInclusiveRange(236, 360));
    expect(tester.getSize(brand).width, tester.getSize(landing).width);
    expect(
      find.descendant(of: landing, matching: find.byType(AspectRatio)),
      findsOneWidget,
    );
    expect(find.text('Editado hace 2 h'), findsWidgets);
  });

  testWidgets('long press opens the tab menu on a narrow screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());

    await tester.longPress(
      find.byKey(const ValueKey('document-tab-Landing page')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Duplicar pestaña'), findsOneWidget);
    expect(find.text('Ctrl+W'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('overflow arrows reveal hidden tabs', (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await tester.pumpAndSettle();

    final firstTab = find.byKey(const ValueKey('document-tab-Landing page'));
    expect(find.byKey(const ValueKey('tab-scroll-left')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-scroll-right')), findsOneWidget);
    final initialX = tester.getTopLeft(firstTab).dx;
    await tester.tap(find.byKey(const ValueKey('tab-scroll-right')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(firstTab).dx, lessThan(initialX));
    await tester.tap(find.byKey(const ValueKey('tab-scroll-left')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(firstTab).dx, closeTo(initialX, 1));
    await tester.tap(find.byTooltip('Nuevo documento'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-tab-Untitled 1')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('creation button follows the selected shape', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await _openLandingPage(tester);

    expect(find.byTooltip('Crear Rectángulo'), findsOneWidget);
    await tester.tap(find.byTooltip('Elegir forma base'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estrella').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Crear Estrella'), findsOneWidget);
  });

  testWidgets('desktop layers width can be dragged and reset', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await _openLandingPage(tester);

    final viewport = find.byKey(const ValueKey('desktop-layers-viewport'));
    final handle = find.byKey(const ValueKey('desktop-layers-resize-handle'));
    expect(tester.getSize(viewport).width, 288);

    await tester.drag(handle, const Offset(48, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(viewport).width, closeTo(336, 1));

    await tester.tap(handle);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(tester.getSize(viewport).width, 288);

    await tester.drag(handle, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(viewport).width, 360);

    await tester.drag(handle, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(viewport).width, 248);

    await tester.tap(find.byKey(const ValueKey('desktop-layers-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(viewport).width, 0);
    await tester.tap(find.byKey(const ValueKey('desktop-layers-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(viewport).width, 248);
  });

  testWidgets('renders the desktop prototype', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await _openLandingPage(tester);

    expect(find.text('Scene'), findsOneWidget);
    expect(find.text('Rectangle'), findsWidgets);
    expect(find.text('Artwork'), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-tool-rail')), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-zoom-control')), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-creation-dock')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desktop-layers-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester
          .getSize(find.byKey(const ValueKey('desktop-layers-viewport')))
          .width,
      0,
    );
    await tester.tap(find.byKey(const ValueKey('desktop-tool-size')));
    await tester.pumpAndSettle();
    expect(find.text('Tamaño'), findsOneWidget);
    expect(find.text('Posición'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desktop-tool-style')));
    await tester.pumpAndSettle();
    expect(find.text('Relleno'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desktop-tool-style')));
    await tester.pumpAndSettle();
    expect(
      tester
          .getSize(find.byKey(const ValueKey('desktop-inspector-viewport')))
          .width,
      0,
    );
    await tester.tap(find.byTooltip('Nuevo documento'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('document-tab-Untitled 1')),
      findsOneWidget,
    );
  });

  testWidgets('switches to the mobile inspector', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await _openLandingPage(tester);

    expect(find.text('Posición'), findsNothing);
    expect(find.text('Sensibilidad'), findsNothing);
    expect(find.byKey(const ValueKey('desktop-tool-rail')), findsNothing);
    expect(find.byKey(const ValueKey('desktop-creation-dock')), findsNothing);
    expect(find.byKey(const ValueKey('move-mode-selector')), findsOneWidget);
    expect(find.byKey(const ValueKey('sensitivity-bar')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('touch-pad-surface'))).height,
      greaterThan(100),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('touch-pad-surface'))).width,
      greaterThan(180),
    );
    expect(find.text('Capas'), findsOneWidget);
    expect(find.text('Mover'), findsOneWidget);
    expect(find.text('UI LAB  /  LANDING PAGE'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('move-mode-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-mode-arrows')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('move-mode-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ruler-x')), findsOneWidget);
    expect(find.byKey(const ValueKey('ruler-y')), findsOneWidget);
    expect(find.byKey(const ValueKey('coordinate-fields')), findsOneWidget);
    expect(find.text('128'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('move-mode-3')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('relative-controls-card')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sensitivity-bar')), findsNothing);
    expect(find.text('Selección'), findsOneWidget);
    expect(find.text('Lienzo'), findsOneWidget);
    await tester.tap(find.text('Padre'));
    await tester.pump();
    expect(find.text('Padre'), findsOneWidget);
    await tester.longPress(find.byKey(const ValueKey('move-mode-selector')));
    await tester.pumpAndSettle();
    expect(find.text('Sensibilidad base'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Estilo'));
    await tester.pumpAndSettle();
    expect(find.text('Relleno'), findsOneWidget);
    expect(find.text('Bordes'), findsOneWidget);
    expect(find.text('Sombras'), findsOneWidget);
    expect(find.byKey(const ValueKey('color-sv')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('fill-chip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('color-editor-dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-sv')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-hue')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-alpha')), findsOneWidget);
    expect(find.byKey(const ValueKey('gradient-stop-editor')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('color-mode-linear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gradient-stop-editor')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('gradient-stop-editor'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('color-sv'))).dy),
    );
    expect(find.byKey(const ValueKey('color-editor-scroll')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('saved-colors-button')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('color-editor-scroll')), findsOneWidget);
    expect(find.byKey(const ValueKey('saved-colors-desktop')), findsOneWidget);
    expect(find.text('+5'), findsOneWidget);
    expect(find.text('Marca'), findsWidgets);
    await tester.ensureVisible(
      find.byKey(const ValueKey('color-folder-folder-1')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.longPress(find.byKey(const ValueKey('color-folder-folder-1')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Mover carpetas'), findsOneWidget);
    expect(find.text('Duplicar carpeta'), findsOneWidget);
    expect(find.text('Eliminar carpeta'), findsOneWidget);
    await tester.tap(find.text('Duplicar carpeta'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.longPress(find.byKey(const ValueKey('color-folder-folder-1')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Mover carpetas'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('finish-folder-reorder')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('color-folder-folder-3')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final dragStart = tester.getCenter(
      find.byKey(const ValueKey('color-folder-folder-1')),
    );
    final dragTarget = tester.getCenter(
      find.byKey(const ValueKey('color-folder-folder-3')),
    );
    final destination = dragTarget + const Offset(28, 0);
    final gesture = await tester.startGesture(dragStart);
    for (var step = 1; step <= 10; step++) {
      await gesture.moveTo(Offset.lerp(dragStart, destination, step / 10)!);
      await tester.pump(const Duration(milliseconds: 45));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    final moved = tester.getTopLeft(
      find.byKey(const ValueKey('color-folder-folder-1')),
    );
    final target = tester.getTopLeft(
      find.byKey(const ValueKey('color-folder-folder-3')),
    );
    expect(moved.dy > target.dy || moved.dx > target.dx, isTrue);
    await tester.tap(find.byKey(const ValueKey('finish-folder-reorder')));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('color-folder-folder-1')));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('folder-destination-folder-2')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('open-folder-2')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Capas'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Scene')).dx, greaterThanOrEqualTo(0));
    expect(find.text('UI LAB  /  LANDING PAGE'), findsOneWidget);
  });

  testWidgets('fits a compact mobile viewport without overflow', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const LayersUiLab());
    await _openLandingPage(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Posición'), findsNothing);
    expect(find.byKey(const ValueKey('move-mode-selector')), findsOneWidget);
    expect(find.byKey(const ValueKey('sensitivity-bar')), findsOneWidget);
  });
}

Future<void> _openLandingPage(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('document-tab-Landing page')));
  await tester.pumpAndSettle();
}

Widget _testExtraSettings(
  BuildContext context,
  UiLabSettingsController controller,
) => const Text('Ajuste adicional');
