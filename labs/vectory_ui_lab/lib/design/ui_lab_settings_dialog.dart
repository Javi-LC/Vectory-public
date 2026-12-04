import 'package:flutter/material.dart';

import 'ui_lab_design.dart';

typedef UiLabSettingsSectionBuilder = Widget Function(
  BuildContext context,
  UiLabSettingsController controller,
);

/// Sections are registered by ID; future app features can add their own.
class UiLabSettingsSection {
  const UiLabSettingsSection({
    required this.id,
    required this.title,
    required this.builder,
  });

  final String id;
  final String title;
  final UiLabSettingsSectionBuilder builder;
}

class UiLabSettingsCatalog {
  UiLabSettingsCatalog([Iterable<UiLabSettingsSection> extra = const []]) {
    register(
      const UiLabSettingsSection(
        id: 'vectory.appearance',
        title: 'Apariencia',
        builder: _buildAppearance,
      ),
    );
    register(
      const UiLabSettingsSection(
        id: 'vectory.motion',
        title: 'Movimiento',
        builder: _buildMotion,
      ),
    );
    for (final section in extra) {
      register(section);
    }
  }

  final Map<String, UiLabSettingsSection> _sections = {};
  Iterable<UiLabSettingsSection> get sections => _sections.values;

  void register(UiLabSettingsSection section) {
    if (!RegExp(r'^[a-z][a-z0-9_-]*\.[a-z][a-z0-9_.-]*$')
        .hasMatch(section.id)) {
      throw ArgumentError.value(
        section.id,
        'id',
        'Use a namespaced setting ID',
      );
    }
    if (_sections.containsKey(section.id)) {
      throw ArgumentError.value(
        section.id,
        'id',
        'Setting ID already registered',
      );
    }
    _sections[section.id] = section;
  }
}

Widget _buildAppearance(
  BuildContext context,
  UiLabSettingsController controller,
) => _AppearanceSettings(controller: controller);

Widget _buildMotion(BuildContext context, UiLabSettingsController controller) =>
    _MotionSettings(controller: controller);

class UiLabSettingsDialog extends StatelessWidget {
  const UiLabSettingsDialog({
    super.key,
    required this.controller,
    required this.catalog,
  });

  final UiLabSettingsController controller;
  final UiLabSettingsCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    return Dialog(
      key: const ValueKey('ui-lab-settings-dialog'),
      backgroundColor: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: colors.menuBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360, maxHeight: 510),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Personalización',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final section in catalog.sections) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 15, bottom: 9),
                          child: Text(
                            section.title,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        section.builder(context, controller),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppearanceSettings extends StatefulWidget {
  const _AppearanceSettings({required this.controller});

  final UiLabSettingsController controller;

  @override
  State<_AppearanceSettings> createState() => _AppearanceSettingsState();
}

class _AppearanceSettingsState extends State<_AppearanceSettings> {
  static const _swatches = [
    Color(0xff2988e5),
    Color(0xff9362ef),
    Color(0xff23a796),
    Color(0xffe48b30),
    Color(0xffde5b92),
  ];

  late final TextEditingController _hexController;
  bool _hexInitialized = false;

  @override
  void initState() {
    super.initState();
    _hexController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hexInitialized) {
      _hexController.text = _hex(context.uiColors.accent);
      _hexInitialized = true;
    }
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  String _hex(Color color) {
    return color.toARGB32().toRadixString(16).substring(2).toUpperCase();
  }

  void _choose(Color color) {
    widget.controller.update(
      widget.controller.preferences.copyWith(accentOverride: color),
    );
    _hexController.text = _hex(color);
  }

  void _submitHex(String raw) {
    final value = raw.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
      _hexController.text = _hex(context.uiColors.accent);
      return;
    }
    _choose(Color(0xff000000 | int.parse(value, radix: 16)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final selected = colors.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Color de acento', style: TextStyle(color: colors.textPrimary)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            for (final color in _swatches)
              Tooltip(
                message:
                    'Acento ${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
                child: InkWell(
                  onTap: () => _choose(color),
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: selected == color
                            ? colors.textPrimary
                            : colors.menuBorder,
                        width: selected == color ? 2 : 1,
                      ),
                    ),
                    child: selected == color
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: color.computeLuminance() > .35
                                ? const Color(0xff111113)
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _hexController,
          maxLength: 7,
          onSubmitted: _submitHex,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'HEX personalizado (Intro para aplicar)',
            counterText: '',
            isDense: true,
            filled: true,
            fillColor: colors.floating,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: colors.menuBorder),
            ),
          ),
        ),
      ],
    );
  }
}

class _MotionSettings extends StatelessWidget {
  const _MotionSettings({required this.controller});

  final UiLabSettingsController controller;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(
      'Reducir movimiento',
      style: TextStyle(color: context.uiColors.textPrimary, fontSize: 13),
    ),
    value: controller.preferences.reduceMotion,
    onChanged: (value) =>
        controller.update(controller.preferences.copyWith(reduceMotion: value)),
  );
}
