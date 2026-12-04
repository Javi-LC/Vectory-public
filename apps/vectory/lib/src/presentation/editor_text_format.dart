import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import '../core/persistence/document_codec.dart';
import 'editor_icons.dart';
import 'editor_menu.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

final class EditorTextFormat extends StatelessWidget {
  const EditorTextFormat({
    required this.controller,
    required this.node,
    required this.enabled,
    super.key,
  });
  final EditorController controller;
  final TextNode node;
  final bool enabled;

  void _open(BuildContext context, {required bool search}) {
    final box = context.findRenderObject();
    if (box is! RenderBox) return;
    final trigger = box.localToGlobal(Offset.zero) & box.size;
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    if (!context.mounted) return;
    showEditorPropertyPanel(
      context: context,
      trigger: trigger,
      builder: (_) =>
          _TextPanel(controller: controller, nodeId: node.id, search: search),
    );
  }

  @override
  Widget build(BuildContext context) => EditorPresetRow(
    children: [
      Builder(
        builder: (context) => EditorPresetButton(
          label: 'Formato y caja',
          onPressed: enabled ? () => _open(context, search: false) : null,
          child: const Text('Formato y caja', textAlign: TextAlign.center),
        ),
      ),
      Builder(
        builder: (context) => EditorPresetButton(
          label: 'Buscar y transformar',
          onPressed: enabled ? () => _open(context, search: true) : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const EditorIcon(EditorGlyph.search, size: 14),
              const SizedBox(width: EditorControlStyle.smallGap),
              const Flexible(
                child: Text('Buscar', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

final class _TextPanel extends StatefulWidget {
  const _TextPanel({
    required this.controller,
    required this.nodeId,
    required this.search,
  });
  final EditorController controller;
  final String nodeId;
  final bool search;

  @override
  State<_TextPanel> createState() => _TextPanelState();
}

enum _FormatTab { typography, box }

final class _TextPanelState extends State<_TextPanel> {
  static const _propertyLabelWidth = 112.0;
  _FormatTab _tab = _FormatTab.typography;
  String _query = '';
  String _replacement = '';
  bool _wholeArtboard = false;
  bool _showInvisibles = false;
  String? _styleMessage;

  EditorController get _controller => widget.controller;
  bool _apply(TextBlockFormat? format) =>
      _controller.selectedNodeId == widget.nodeId &&
      _controller.updateSelectedTextFormat(format);

  Future<void> _copyStyle(TextNode node) async {
    await Clipboard.setData(ClipboardData(text: encodeTextStyle(node)));
    if (mounted) setState(() => _styleMessage = 'Estilo copiado');
  }

  Future<void> _pasteStyle() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _controller.selectedNodeId != widget.nodeId) return;
    try {
      final style = decodeTextStyle(data?.text ?? '');
      final applied = _controller.updateSelectedTextFormat(
        style.format,
        fontSize: style.fontSize,
      );
      setState(
        () => _styleMessage = applied
            ? 'Estilo aplicado'
            : 'El estilo es incompatible con los efectos del bloque',
      );
    } on FormatException {
      setState(
        () => _styleMessage = 'No hay un estilo de Vectory en el portapapeles',
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final node = _controller.selectedNode;
      final editable =
          node is TextNode &&
          node.id == widget.nodeId &&
          _controller.canEditSelectedNode &&
          !_controller.isDragging;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EditorPanelHeader(
            title: widget.search ? 'Buscar y transformar' : 'Formato y caja',
            trailing: IconButton(
              tooltip: 'Cerrar panel de texto',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                FocusManager.instance.applyFocusChangesIfNeeded();
                Navigator.of(context).pop();
              },
            ),
          ),
          if (editable)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(EditorMenuStyle.horizontalInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: EditorControlStyle.rowGap,
                  children: widget.search
                      ? _searchControls(node)
                      : _formatControls(node),
                ),
              ),
            ),
        ],
      );
    },
  );

  List<Widget> _formatControls(TextNode node) {
    final format = node.format;
    return [
      _option(
        'Composición',
        format != null,
        const {false: 'Una línea', true: 'Multilínea'},
        (value) => _apply(value ? const TextBlockFormat() : null),
        enabled: node.canFormatText,
      ),
      if (!node.canFormatText)
        _status(
          'Quita el contorno de letras o el cristal para activar la composición multilínea.',
        ),
      if (format != null) ...[
        EditorPresetRow(
          children: [
            for (final (tab, label) in const [
              (_FormatTab.typography, 'Tipografía'),
              (_FormatTab.box, 'Caja'),
            ])
              _action(
                label,
                () => setState(() => _tab = tab),
                selected: _tab == tab,
              ),
          ],
        ),
        if (_tab == _FormatTab.box) ...[
          _option('Alineación vertical', format.verticalAlignment, const {
            TextBlockVerticalAlignment.top: 'Arriba',
            TextBlockVerticalAlignment.middle: 'Centro',
            TextBlockVerticalAlignment.bottom: 'Abajo',
          }, (value) => _apply(format.copyWith(verticalAlignment: value))),
          _option('Desbordamiento', format.overflow, const {
            TextBlockOverflow.clip: 'Recortar',
            TextBlockOverflow.visible: 'Mostrar',
          }, (value) => _apply(format.copyWith(overflow: value))),
          _option('Lista', format.list, const {
            TextBlockList.none: 'Sin lista',
            TextBlockList.bullets: 'Viñetas',
            TextBlockList.numbers: 'Numerada',
          }, (value) => _apply(format.copyWith(list: value))),
          _number(
            'Margen interior',
            format.padding,
            (value) => _apply(format.copyWith(padding: value)),
          ),
          _number(
            'Sangría',
            format.indent,
            (value) => _apply(format.copyWith(indent: value)),
          ),
          _number(
            'Espacio entre párrafos',
            format.paragraphSpacing,
            (value) => _apply(format.copyWith(paragraphSpacing: value)),
          ),
        ] else ...[
          _number(
            'Peso de Inter',
            format.weight,
            (value) =>
                value == value.round() &&
                _apply(format.copyWith(weight: value.toInt())),
          ),
          _toggle(
            'Cursiva',
            format.italic,
            (v) => _apply(format.copyWith(italic: v)),
          ),
          _toggle(
            'Subrayado',
            format.underline,
            (v) => _apply(format.copyWith(underline: v)),
          ),
          _toggle(
            'Tachado',
            format.strikeThrough,
            (v) => _apply(format.copyWith(strikeThrough: v)),
          ),
          _toggle(
            'Kerning',
            format.kerning,
            (v) => _apply(format.copyWith(kerning: v)),
          ),
          _toggle(
            'Ligaduras',
            format.ligatures,
            (v) => _apply(format.copyWith(ligatures: v)),
          ),
          _toggle(
            'Cifras tabulares',
            format.tabularNumbers,
            (v) => _apply(format.copyWith(tabularNumbers: v)),
          ),
          _toggle(
            'Caracteres alternativos',
            format.stylisticAlternates,
            (v) => _apply(format.copyWith(stylisticAlternates: v)),
          ),
          _option('Posición de los caracteres', format.script, const {
            TextBlockScript.normal: 'Normal',
            TextBlockScript.superscript: 'Superíndice',
            TextBlockScript.subscript: 'Subíndice',
          }, (value) => _apply(format.copyWith(script: value))),
          _number(
            'Tamaño óptico de Inter',
            format.opticalSize,
            (value) => _apply(format.copyWith(opticalSize: value)),
          ),
          if (format.underline || format.strikeThrough) ...[
            _option('Trazo de decoración', format.decoration, const {
              TextBlockDecoration.solid: 'Continuo',
              TextBlockDecoration.doubleLine: 'Doble',
              TextBlockDecoration.dotted: 'Punteado',
              TextBlockDecoration.dashed: 'Discontinuo',
              TextBlockDecoration.wavy: 'Ondulado',
            }, (value) => _apply(format.copyWith(decoration: value))),
            _number(
              'Grosor de decoración',
              format.decorationThickness,
              (value) => _apply(format.copyWith(decorationThickness: value)),
            ),
          ],
        ],
      ],
      const Divider(height: 1),
      EditorPresetRow(
        children: [
          _action('Copiar estilo', () => _copyStyle(node)),
          _action('Pegar estilo', _pasteStyle),
        ],
      ),
      if (_styleMessage case final message?) _status(message),
    ];
  }

  List<Widget> _searchControls(TextNode node) {
    final matches = _controller.countTextMatches(
      _query,
      wholeArtboard: _wholeArtboard,
    );
    return [
      _option('Buscar en', _wholeArtboard, const {
        false: 'Bloque activo',
        true: 'Capas editables',
      }, (value) => setState(() => _wholeArtboard = value)),
      _textField('Buscar', _query, (value) => setState(() => _query = value)),
      _textField(
        'Reemplazar por',
        _replacement,
        (value) => setState(() => _replacement = value),
      ),
      if (_query.isNotEmpty)
        _status(matches == 1 ? '1 coincidencia' : '$matches coincidencias'),
      _action(
        'Reemplazar todo',
        matches > 0 && _query != _replacement
            ? () => _controller.replaceTextMatches(
                _query,
                _replacement,
                wholeArtboard: _wholeArtboard,
              )
            : null,
      ),
      const Divider(height: 1),
      EditorPresetRow(
        children: [
          _action(
            'Mayúsculas',
            () => _controller.updateSelectedText(node.text.toUpperCase()),
          ),
          _action(
            'Minúsculas',
            () => _controller.updateSelectedText(node.text.toLowerCase()),
          ),
        ],
      ),
      _toggle(
        'Marcas de texto',
        _showInvisibles,
        (value) => setState(() => _showInvisibles = value),
      ),
      if (_showInvisibles)
        _status(
          node.text
              .replaceAll(' ', '·')
              .replaceAll('\t', '→')
              .replaceAll('\n', '¶\n'),
        ),
    ];
  }

  Widget _status(String text) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: TextStyle(color: EditorShellStyle.colorsOf(context).muted),
    ),
  );

  Widget _action(String label, VoidCallback? action, {bool selected = false}) =>
      EditorPresetButton(
        label: label,
        onPressed: action,
        selected: selected,
        child: Text(
          label,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
        ),
      );

  Widget _toggle(String label, bool value, ValueChanged<bool> change) =>
      _option(label, value, const {true: 'Sí', false: 'No'}, change);

  Widget _textField(String label, String value, ValueChanged<String> change) =>
      EditorPropertyRow(
        labelWidth: _propertyLabelWidth,
        label: label,
        child: EditorValueField(
          key: ValueKey(label),
          label: label,
          value: value,
          compact: !EditorControlStyle.touchOf(context),
          labelOnRight: true,
          displayLabel: '',
          onChanged: change,
          onCommit: (_) => true,
        ),
      );

  Widget _number(String label, num value, bool Function(double) change) =>
      EditorPropertyRow(
        labelWidth: _propertyLabelWidth,
        label: label,
        child: EditorValueField(
          key: ValueKey(label),
          label: label,
          displayLabel: '',
          value: value.toString(),
          compact: !EditorControlStyle.touchOf(context),
          labelOnRight: true,
          keyboardType: const TextInputType.numberWithOptions(
            signed: true,
            decimal: true,
          ),
          onCommit: (input) {
            final value = double.tryParse(input.trim().replaceAll(',', '.'));
            return value != null && value.isFinite && change(value);
          },
        ),
      );

  Widget _option<T>(
    String label,
    T value,
    Map<T, String> options,
    ValueChanged<T> change, {
    bool enabled = true,
  }) {
    final colors = EditorShellStyle.colorsOf(context);
    final field = Container(
      constraints: BoxConstraints(
        minHeight: EditorControlStyle.touchOf(context)
            ? EditorControlStyle.touchButtonExtent
            : EditorControlStyle.compactFieldHeight,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: EditorControlStyle.labelGap,
      ),
      decoration: BoxDecoration(
        color: colors.control,
        borderRadius: BorderRadius.circular(EditorControlStyle.fieldRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              options[value]!,
              style: TextStyle(color: enabled ? colors.text : colors.muted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: colors.muted,
          ),
        ],
      ),
    );
    return EditorPropertyRow(
      labelWidth: _propertyLabelWidth,
      label: label,
      child: enabled
          ? EditorMenuButton<T>(
              tooltip: label,
              width: EditorMenuStyle.compactWidth,
              itemBuilder: (_) => [
                for (final entry in options.entries)
                  EditorMenuItem<T>(
                    value: entry.key,
                    child: Row(
                      children: [
                        Expanded(child: Text(entry.value)),
                        if (entry.key == value)
                          const Icon(Icons.check_rounded, size: 16),
                      ],
                    ),
                  ),
              ],
              onSelected: change,
              child: field,
            )
          : field,
    );
  }
}
