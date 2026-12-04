import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'glass_lab_controller.dart';
import 'glass_lab_export.dart';
import 'glass_lab_renderer.dart';

final class GlassLabScreen extends StatefulWidget {
  const GlassLabScreen({this.controller, super.key});
  final GlassLabController? controller;
  @override
  State<GlassLabScreen> createState() => _GlassLabScreenState();
}

final class _GlassLabScreenState extends State<GlassLabScreen>
    with SingleTickerProviderStateMixin {
  late final controller = widget.controller ?? GlassLabController();
  final camera = TransformationController();
  final boardKey = GlobalKey();
  Offset dragAnchor = Offset.zero;
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );
  GlassLabRenderer? renderer;
  Object? loadingError;
  String? renderError;
  GlassBackground background = GlassBackground.colors;
  GlassShape shape = GlassShape.card;
  Offset light = const Offset(-.5, -.866);
  bool enabled = true, animating = false, diagnostics = false, fitted = false;
  GlassPngSize pngSize = GlassPngSize.standard;
  bool exporting = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    ui.FragmentProgram.fromAsset('packages/vectory/shaders/liquid_glass.frag')
        .then(
          (program) {
            if (mounted) setState(() => renderer = GlassLabRenderer(program));
          },
          onError: (Object error) {
            if (mounted) setState(() => loadingError = error);
          },
        );
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final error = renderer?.lastError?.toString();
      if (diagnostics || renderError != error) {
        setState(() => renderError = error);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    motion.dispose();
    camera.dispose();
    renderer?.dispose();
    if (widget.controller == null) controller.dispose();
    super.dispose();
  }

  void flush() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
  }

  void commit() {
    flush();
    controller.commit();
  }

  void fit(Size size) {
    final scale = math.min(size.width / 960, size.height / 640).clamp(.15, 1.5);
    camera.value = Matrix4.identity()
      ..translateByDouble(
        (size.width - 960 * scale) / 2,
        (size.height - 640 * scale) / 2,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, scale, 1);
  }

  void zoom(double factor) {
    final old = camera.value.getMaxScaleOnAxis();
    final next = (old * factor).clamp(.15, 4.0);
    final matrix = camera.value.clone();
    matrix.scaleByDouble(next / old, next / old, next / old, 1);
    camera.value = matrix;
  }

  Future<void> export() async {
    if (exporting || renderer == null) return;
    commit();
    final program = renderer!.program;
    final size = pngSize;
    final scene = GlassExportScene(
      material: controller.material,
      background: background,
      shape: shape,
      text: controller.text,
      position: Offset(controller.position.x, controller.position.y),
      enabled: enabled,
      movement: animating ? motion.value * 6.283185307 : 0,
      light: light,
    );
    setState(() => exporting = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final bytes = await renderGlassPng(program, scene, size: size);
      final folder = Directory(
        '${Directory.systemTemp.path}/vectory-effects-lab',
      );
      await folder.create(recursive: true);
      final file = File(
        '${folder.path}/glass-${size.width}x${size.height}-${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);
      await Clipboard.setData(ClipboardData(text: file.path));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PNG guardado. Ruta copiada: ${file.path}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo exportar: $error')));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Widget button(String id, String title, IconData icon, VoidCallback? action) =>
      IconButton(
        key: ValueKey('glass-lab-$id'),
        tooltip: title,
        icon: Icon(icon, size: 20),
        onPressed: action,
      );
  Widget toolbar() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        button('back', 'Volver a sombras', Icons.arrow_back, () {
          commit();
          Navigator.of(context).pop();
        }),
        const Text(
          'Cristal',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 16),
        DropdownButton<GlassShape>(
          key: const Key('glass-lab-shape'),
          value: shape,
          onChanged: (v) {
            if (v != null) {
              commit();
              setState(() => shape = v);
            }
          },
          items: [
            for (final s in GlassShape.values)
              DropdownMenuItem(
                value: s,
                child: Text(switch (s) {
                  GlassShape.card => 'Tarjeta',
                  GlassShape.capsule => 'Cápsula',
                  GlassShape.circle => 'Círculo',
                  GlassShape.text => 'Texto',
                }),
              ),
          ],
        ),
        const SizedBox(width: 16),
        DropdownButton<GlassBackground>(
          key: const Key('glass-lab-background'),
          value: background,
          onChanged: (v) {
            if (v != null) {
              commit();
              setState(() => background = v);
            }
          },
          items: [
            for (final b in GlassBackground.values)
              DropdownMenuItem(
                value: b,
                child: Text(switch (b) {
                  GlassBackground.colors => 'Colores',
                  GlassBackground.text => 'Texto',
                  GlassBackground.dark => 'Oscuro',
                  GlassBackground.transparent => 'Transparente',
                }),
              ),
          ],
        ),
        button(
          'undo',
          'Deshacer',
          Icons.undo,
          controller.canUndo
              ? () {
                  flush();
                  controller.undo();
                }
              : null,
        ),
        button(
          'redo',
          'Rehacer',
          Icons.redo,
          controller.canRedo
              ? () {
                  flush();
                  controller.redo();
                }
              : null,
        ),
        button(
          'toggle',
          enabled ? 'Sin cristal' : 'Con cristal',
          enabled ? Icons.visibility : Icons.visibility_off,
          () => setState(() => enabled = !enabled),
        ),
        button(
          'animate',
          animating ? 'Detener fondo' : 'Animar fondo',
          animating ? Icons.pause : Icons.play_arrow,
          () {
            setState(() => animating = !animating);
            if (animating) {
              motion.repeat();
            } else {
              motion.stop();
            }
          },
        ),
        button(
          'metrics',
          'Métricas',
          Icons.speed,
          () => setState(() => diagnostics = !diagnostics),
        ),
        button('copy', 'Copiar ajustes', Icons.copy, () async {
          flush();
          await Clipboard.setData(ClipboardData(text: controller.encode()));
        }),
        button('paste', 'Pegar ajustes', Icons.paste, () async {
          final data = await Clipboard.getData(Clipboard.kTextPlain);
          if (!mounted || data?.text == null) return;
          try {
            controller.decode(data!.text!);
          } catch (error) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Ajustes inválidos: $error')),
              );
            }
          }
        }),
        IconButton(
          key: const Key('glass-lab-export'),
          tooltip: exporting
              ? 'Exportando PNG…'
              : 'Exportar PNG ${pngSize.label}',
          icon: exporting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download, size: 20),
          onPressed: renderer == null || exporting ? null : export,
        ),
      ],
    ),
  );
  Widget inspector() => Material(
    color: const Color(0xff1b1b1e),
    child: SingleChildScrollView(
      key: const Key('glass-lab-inspector'),
      child: controller.editing
          ? EditorGlassPicker(
              key: ValueKey('glass-session-${controller.session}'),
              initialMaterial: controller.material,
              onChanged: controller.preview,
              onClose: controller.commit,
              onCancel: controller.cancel,
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Material',
                    style: TextStyle(color: EditorShellStyle.muted),
                  ),
                  if (shape == GlassShape.text) ...[
                    const SizedBox(height: 12),
                    EditorPropertyRow(
                      label: 'Texto',
                      child: EditorValueField(
                        key: const Key('glass-lab-text'),
                        label: 'Texto de cristal',
                        value: controller.text,
                        displayLabel: '',
                        onCommit: (value) {
                          try {
                            GlassLabController.validateText(value);
                            renderer?.textPath(value);
                          } catch (_) {
                            return false;
                          }
                          return controller.changeText(value);
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Inter Bold · una línea · hasta 24 caracteres',
                      style: TextStyle(
                        color: EditorShellStyle.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextButton(
                    key: const Key('glass-lab-edit'),
                    onPressed: controller.edit,
                    child: const Text('Editar cristal'),
                  ),
                  const SizedBox(height: 12),
                  EditorPropertyRow(
                    label: 'PNG',
                    child: DropdownButton<GlassPngSize>(
                      key: const Key('glass-lab-png-size'),
                      value: pngSize,
                      isExpanded: true,
                      onChanged: exporting
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => pngSize = value);
                              }
                            },
                      items: [
                        for (final size in GlassPngSize.values)
                          DropdownMenuItem(
                            value: size,
                            child: Text(size.label),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Exportación de alta calidad. El zoom no cambia el PNG.',
                    style: TextStyle(
                      color: EditorShellStyle.muted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Arrastra el objeto para moverlo. Mueve el cursor para cambiar su reflejo y anima el fondo para revisar la refracción.',
                    style: TextStyle(color: EditorShellStyle.muted),
                  ),
                ],
              ),
            ),
    ),
  );
  Widget viewport() => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (!fitted) {
        fitted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) fit(size);
        });
      }
      return Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: camera,
              constrained: false,
              panEnabled: !controller.moving,
              scaleEnabled: !controller.moving,
              minScale: .15,
              maxScale: 4,
              child: RawGestureDetector(
                key: boardKey,
                gestures: {
                  _ObjectPanGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        _ObjectPanGestureRecognizer
                      >(() => _ObjectPanGestureRecognizer(), (recognizer) {
                        recognizer.dragStartBehavior = DragStartBehavior.down;
                        recognizer.hitTest = (point) {
                          final box = boardKey.currentContext
                              ?.findRenderObject();
                          if (box is! RenderBox || renderer == null) {
                            return false;
                          }
                          try {
                            return renderer!.hitTest(
                              shape,
                              controller.text,
                              Offset(
                                controller.position.x,
                                controller.position.y,
                              ),
                              box.globalToLocal(point),
                            );
                          } catch (_) {
                            return false;
                          }
                        };
                        recognizer.onStart = (details) {
                          commit();
                          controller.startMove();
                          dragAnchor =
                              details.localPosition -
                              Offset(
                                controller.position.x,
                                controller.position.y,
                              );
                        };
                        recognizer.onUpdate = (details) {
                          if (!controller.moving || renderer == null) return;
                          final bounds = renderer!.objectBounds(
                            shape,
                            controller.text,
                          );
                          final next = details.localPosition - dragAnchor;
                          controller.previewMove(
                            Vec2(
                              next.dx.clamp(-bounds.left, 960 - bounds.right),
                              next.dy.clamp(-bounds.top, 640 - bounds.bottom),
                            ),
                          );
                        };
                        recognizer.onEnd = (_) => controller.commit();
                        recognizer.onCancel = controller.cancel;
                      }),
                },
                child: MouseRegion(
                  onHover: (event) {
                    final point = event.localPosition;
                    Rect bounds;
                    try {
                      bounds =
                          renderer?.objectBounds(shape, controller.text) ??
                          const Rect.fromLTWH(300, 170, 360, 300);
                    } catch (_) {
                      return;
                    }
                    final center =
                        bounds.center +
                        Offset(controller.position.x, controller.position.y);
                    final direction = point - center;
                    if (direction.distance > 1) {
                      setState(() => light = direction / direction.distance);
                    }
                  },
                  cursor: controller.moving
                      ? SystemMouseCursors.grabbing
                      : SystemMouseCursors.basic,
                  child: CustomPaint(
                    key: const Key('glass-lab-board'),
                    size: const Size(960, 640),
                    painter: _GlassPainter(
                      renderer,
                      controller.material,
                      background,
                      shape,
                      camera.value.getMaxScaleOnAxis() *
                          MediaQuery.devicePixelRatioOf(context),
                      enabled,
                      animating ? motion.value * 6.283185307 : 0,
                      light,
                      controller.text,
                      Offset(controller.position.x, controller.position.y),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Material(
              color: const Color(0xe6222226),
              borderRadius: BorderRadius.circular(10),
              child: Row(
                children: [
                  button('zoom-out', 'Alejar', Icons.remove, () {
                    zoom(.8);
                  }),
                  Text('${(camera.value.getMaxScaleOnAxis() * 100).round()}%'),
                  button('zoom-in', 'Acercar', Icons.add, () {
                    zoom(1.25);
                  }),
                  button('fit', 'Encajar', Icons.fit_screen, () => fit(size)),
                ],
              ),
            ),
          ),
          if (loadingError != null || renderError != null)
            Positioned(
              left: 12,
              right: 12,
              top: 12,
              child: Material(
                color: const Color(0xff603020),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('${loadingError ?? renderError}'),
                ),
              ),
            ),
          if (renderer == null && loadingError == null)
            const Center(child: CircularProgressIndicator()),
        ],
      );
    },
  );
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([controller, camera, motion]),
    builder: (context, _) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): controller.cancel,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          flush();
          controller.undo();
        },
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): () {
          flush();
          controller.redo();
        },
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              toolbar(),
              const Divider(height: 1),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => box.maxWidth < 850
                      ? Column(
                          children: [
                            Expanded(child: viewport()),
                            SizedBox(
                              height: (box.maxHeight * .56).clamp(0, 440),
                              child: inspector(),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: viewport()),
                            const VerticalDivider(width: 1),
                            SizedBox(width: 360, child: inspector()),
                          ],
                        ),
                ),
              ),
              if (diagnostics && renderer != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'CPU ${(renderer!.lastCpuUs / 1000).toStringAsFixed(2)} ms · fondo ${renderer!.backdrop.generations} preparaciones / ${renderer!.backdrop.hits} reutilizaciones · ${(renderer!.backdrop.bytes / 1048576).toStringAsFixed(1)} MiB · escala ${renderer!.backdrop.scale.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: EditorShellStyle.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

final class _GlassPainter extends CustomPainter {
  const _GlassPainter(
    this.renderer,
    this.material,
    this.background,
    this.shape,
    this.scale,
    this.enabled,
    this.movement,
    this.light,
    this.text,
    this.position,
  );
  final GlassLabRenderer? renderer;
  final GlassMaterial material;
  final GlassBackground background;
  final GlassShape shape;
  final double scale, movement;
  final bool enabled;
  final Offset light, position;
  final String text;
  @override
  void paint(Canvas canvas, Size size) => renderer?.paint(
    canvas,
    material: material,
    background: background,
    shape: shape,
    text: text,
    position: position,
    scale: scale,
    enabled: enabled,
    movement: movement,
    light: light,
  );
  @override
  bool shouldRepaint(_GlassPainter old) =>
      renderer != old.renderer ||
      material != old.material ||
      background != old.background ||
      shape != old.shape ||
      scale != old.scale ||
      enabled != old.enabled ||
      movement != old.movement ||
      light != old.light ||
      text != old.text ||
      position != old.position;
}

final class _ObjectPanGestureRecognizer extends PanGestureRecognizer {
  bool Function(Offset)? hitTest;
  @override
  bool isPointerAllowed(PointerEvent event) =>
      hitTest?.call(event.position) == true && super.isPointerAllowed(event);
}
