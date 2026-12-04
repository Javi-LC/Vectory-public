part of '../editor_workspace_home.dart';

/// In-place import form. File-picker integration can supply the same callback.
class _HomeImportForm extends StatefulWidget {
  const _HomeImportForm({required this.onImport});
  final ValueChanged<String> onImport;
  @override
  State<_HomeImportForm> createState() => _HomeImportFormState();
}

class _HomeImportFormState extends State<_HomeImportForm> {
  final _source = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    setState(() {
      _source.text = data?.text ?? '';
      _error = null;
    });
  }

  void _import() {
    try {
      widget.onImport(_source.text);
    } on Object {
      if (mounted) {
        setState(
          () =>
              _error = 'Pega un proyecto Vectory JSON válido (máximo 16 MiB).',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.homeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pega el contenido de un proyecto Vectory JSON.',
            style: TextStyle(color: colors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('home-import-source'),
            controller: _source,
            minLines: 3,
            maxLines: 3,
            style: TextStyle(color: colors.textPrimary, fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Proyecto JSON',
              filled: true,
              fillColor: colors.floating,
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.menuBorder),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              key: const ValueKey('home-import-error'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(onPressed: _paste, child: const Text('Pegar')),
              const Spacer(),
              FilledButton(
                key: const ValueKey('home-confirm-import'),
                onPressed: _import,
                child: const Text('Importar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
