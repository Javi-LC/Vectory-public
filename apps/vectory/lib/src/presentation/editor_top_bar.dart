import 'package:flutter/material.dart';

import '../application/editor_controller.dart';
import '../application/editor_workspace.dart';
import '../core/export/document_export.dart';
import 'editor_document_tabs.dart';
import 'editor_icons.dart';
import 'editor_menu.dart';
import 'editor_shell_style.dart';
import 'window_chrome.dart';

enum _WorkspaceAction { open, save, undo, redo, png, svg }

final class EditorTopBar extends StatelessWidget {
  const EditorTopBar({
    required this.controller,
    required this.workspace,
    required this.onCloseTab,
    required this.onOpen,
    required this.onSave,
    required this.onExport,
    required this.onCloseWindow,
    this.onRecoveryStatus,
    super.key,
  });

  final EditorController controller;
  final EditorWorkspace workspace;
  final ValueChanged<EditorController> onCloseTab;
  final VoidCallback onOpen;
  final VoidCallback onSave;
  final ValueChanged<DocumentExportFormat> onExport;
  final VoidCallback onCloseWindow;
  final VoidCallback? onRecoveryStatus;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final editingGesture =
        controller.isDragging && !controller.isEditingAppearance;
    final canPersist =
        controller.persistenceAvailable &&
        !controller.isBusy &&
        !editingGesture;
    final canExport =
        controller.exportAvailable && !controller.isBusy && !editingGesture;
    return SafeArea(
      bottom: false,
      child: Container(
        height: 34,
        padding: EdgeInsets.zero,
        color: const Color(0xff050506),
        foregroundDecoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.border.withValues(alpha: .55)),
          ),
        ),
        child: Row(
          children: [
            EditorMenuButton<_WorkspaceAction>(
              key: const Key('project-actions-button'),
              tooltip: 'Acciones del documento',
              width: 260,
              onSelected: (action) => switch (action) {
                _WorkspaceAction.open => onOpen(),
                _WorkspaceAction.save => onSave(),
                _WorkspaceAction.undo => controller.undo(),
                _WorkspaceAction.redo => controller.redo(),
                _WorkspaceAction.png => onExport(DocumentExportFormat.png),
                _WorkspaceAction.svg => onExport(DocumentExportFormat.svg),
              },
              itemBuilder: (_) => [
                _item(
                  context,
                  _WorkspaceAction.open,
                  'Abrir copia local',
                  Icons.folder_open_rounded,
                  'Ctrl+O',
                  canPersist,
                ),
                _item(
                  context,
                  _WorkspaceAction.save,
                  'Guardar',
                  Icons.save_outlined,
                  'Ctrl+S',
                  canPersist,
                ),
                const PopupMenuDivider(height: 9),
                _item(
                  context,
                  _WorkspaceAction.undo,
                  'Deshacer',
                  Icons.undo_rounded,
                  'Ctrl+Z',
                  controller.canUndo,
                ),
                _item(
                  context,
                  _WorkspaceAction.redo,
                  'Rehacer',
                  Icons.redo_rounded,
                  'Ctrl+Y',
                  controller.canRedo,
                ),
                const PopupMenuDivider(height: 9),
                _item(
                  context,
                  _WorkspaceAction.png,
                  'Exportar PNG',
                  Icons.image_outlined,
                  '',
                  canExport,
                ),
                _item(
                  context,
                  _WorkspaceAction.svg,
                  'Exportar SVG',
                  Icons.code_rounded,
                  '',
                  canExport,
                ),
              ],
              child: Container(
                width: 52,
                height: 34,
                decoration: workspace.isHome
                    ? BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: colors.border.withValues(alpha: .55),
                          ),
                        ),
                      )
                    : null,
                child: Center(
                  child: Text(
                    'V',
                    style: TextStyle(
                      color: colors.muted,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
            Tooltip(
              message: 'Inicio',
              child: InkWell(
                key: const Key('home-button'),
                onTap: workspace.showHome,
                child: Container(
                  width: 44,
                  height: 34,
                  color: workspace.isHome ? colors.panel : null,
                  alignment: Alignment.center,
                  child: EditorIcon(
                    EditorGlyph.home,
                    size: 19,
                    color: colors.text,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  if (WindowChrome.available)
                    const Positioned.fill(
                      child: _WindowDragArea(child: SizedBox.expand()),
                    ),
                  Positioned.fill(
                    child: EditorDocumentTabs(
                      workspace: workspace,
                      onClose: onCloseTab,
                    ),
                  ),
                ],
              ),
            ),
            if (controller.recoveryAvailable &&
                controller.recoveryPhase != RecoveryPhase.idle)
              IconButton(
                key: const Key('recovery-status-button'),
                tooltip: controller.recoveryMessage,
                onPressed: onRecoveryStatus,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                iconSize: 16,
                icon: Icon(
                  controller.recoveryPhase == RecoveryPhase.failed
                      ? Icons.warning_amber_rounded
                      : controller.recoveryPhase == RecoveryPhase.saving
                      ? Icons.more_horiz_rounded
                      : Icons.restore_rounded,
                  color: controller.recoveryPhase == RecoveryPhase.failed
                      ? Theme.of(context).colorScheme.error
                      : colors.muted,
                ),
              ),
            if (WindowChrome.available &&
                MediaQuery.sizeOf(context).width >= 900) ...[
              const _WindowButton(kind: _WindowButtonKind.minimize),
              const _WindowButton(kind: _WindowButtonKind.maximize),
              _WindowButton(
                kind: _WindowButtonKind.close,
                onClose: onCloseWindow,
              ),
            ],
          ],
        ),
      ),
    );
  }

  EditorMenuItem<_WorkspaceAction> _item(
    BuildContext context,
    _WorkspaceAction action,
    String label,
    IconData icon,
    String shortcut,
    bool enabled,
  ) => EditorMenuItem(
    value: action,
    enabled: enabled,
    child: Row(
      children: [
        Icon(icon, size: 19, color: EditorShellStyle.colorsOf(context).muted),
        const SizedBox(width: 13),
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Text(
          shortcut,
          style: TextStyle(
            fontSize: 11,
            color: EditorShellStyle.colorsOf(context).muted,
          ),
        ),
      ],
    ),
  );
}

final class _WindowDragArea extends StatelessWidget {
  const _WindowDragArea({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: WindowChrome.available ? (_) => WindowChrome.drag() : null,
      onDoubleTap: WindowChrome.available ? WindowChrome.toggleMaximize : null,
      child: child,
    );
  }
}

enum _WindowButtonKind { minimize, maximize, close }

final class _WindowButton extends StatefulWidget {
  const _WindowButton({required this.kind, this.onClose});

  final _WindowButtonKind kind;
  final VoidCallback? onClose;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

final class _WindowButtonState extends State<_WindowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final close = widget.kind == _WindowButtonKind.close;
    final tooltip = switch (widget.kind) {
      _WindowButtonKind.minimize => 'Minimizar',
      _WindowButtonKind.maximize => 'Maximizar o restaurar',
      _WindowButtonKind.close => 'Cerrar',
    };
    final onPressed = switch (widget.kind) {
      _WindowButtonKind.minimize => WindowChrome.minimize,
      _WindowButtonKind.maximize => WindowChrome.toggleMaximize,
      _WindowButtonKind.close => widget.onClose ?? WindowChrome.close,
    };
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: Key('window-${widget.kind.name}-button'),
          onTap: onPressed,
          child: AnimatedContainer(
            duration: EditorShellStyle.motion(context),
            width: 40,
            height: 36,
            color: _hovered
                ? close
                      ? EditorShellStyle.colorsOf(context).danger
                            .withValues(alpha: .2)
                      : EditorShellStyle.colorsOf(context).hover
                : Colors.transparent,
            alignment: Alignment.center,
            child: CustomPaint(
              size: const Size(11, 11),
              painter: _WindowGlyphPainter(
                kind: widget.kind,
                color: _hovered && close
                    ? Colors.white
                    : EditorShellStyle.colorsOf(context).muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _WindowGlyphPainter extends CustomPainter {
  const _WindowGlyphPainter({required this.kind, required this.color});

  final _WindowButtonKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    switch (kind) {
      case _WindowButtonKind.minimize:
        canvas.drawLine(const Offset(2, 6), const Offset(9, 6), paint);
      case _WindowButtonKind.maximize:
        canvas.drawRect(const Rect.fromLTWH(2, 2, 7, 7), paint);
      case _WindowButtonKind.close:
        canvas.drawLine(const Offset(2, 2), const Offset(9, 9), paint);
        canvas.drawLine(const Offset(9, 2), const Offset(2, 9), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WindowGlyphPainter oldDelegate) =>
      kind != oldDelegate.kind || color != oldDelegate.color;
}
