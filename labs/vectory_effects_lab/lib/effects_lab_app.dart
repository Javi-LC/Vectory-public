import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'lab_assets.dart';
import 'lab_controller.dart';
import 'lab_renderer.dart';
import 'lab_scenes.dart';
import 'glass_lab_screen.dart';

final class EffectsLabApp extends StatelessWidget {
  const EffectsLabApp({this.controller, super.key});
  final EffectsLabController? controller;
  @override
  Widget build(BuildContext context) => DefaultAssetBundle(
    bundle: LabAssets(),
    child: MaterialApp(
      title: 'Vectory Effects Lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Inter',
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff2994ed),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xff111113),
        extensions: const [EditorPanelColors()],
      ),
      home: EffectsLabScreen(controller: controller),
    ),
  );
}

final class EffectsLabScreen extends StatefulWidget {
  const EffectsLabScreen({this.controller, super.key});
  final EffectsLabController? controller;
  @override
  State<EffectsLabScreen> createState() => _EffectsLabScreenState();
}

final class _EffectsLabScreenState extends State<EffectsLabScreen>
    with SingleTickerProviderStateMixin {
  late final EffectsLabController controller =
      widget.controller ?? EffectsLabController();
  final renderer = EffectsSceneRenderer();
  final camera = TransformationController();
  final library = FillLibraryController()
    ..replace(
      nextId: 1,
      recents: [],
      folders: [
        FillFolder(
          id: 'folder-0',
          name: 'Efectos',
          fills: [
            const SavedFill(ArgbColor(0x66000000)),
            SavedFill(
              const ArgbColor(0x99ffffff),
              FillGradient(
                kind: GradientKind.linear,
                stops: const [
                  GradientStop(0, ArgbColor(0xff7f55ff)),
                  GradientStop(1, ArgbColor(0xffff4bbc)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );
  LabScene scene = LabScene.wallReference;
  LabBackground background = LabBackground.white;
  String selected = 'wall-card';
  bool showEffects = true,
      mobilePreview = false,
      diagnostics = false,
      animating = false,
      exporting = false;
  final timings = <ui.FrameTiming>[];
  Timer? timer;
  bool fitted = false;
  List<DocumentNode> get nodes => labScenes[scene]!;
  DocumentNode get node => nodes.firstWhere((n) => n.id == selected);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_frames);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && diagnostics) setState(() {});
    });
  }

  void _frames(List<ui.FrameTiming> frames) {
    timings.addAll(frames);
    if (timings.length > 120) timings.removeRange(0, timings.length - 120);
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeTimingsCallback(_frames);
    motion.dispose();
    renderer.dispose();
    camera.dispose();
    library.dispose();
    if (widget.controller == null) controller.dispose();
    super.dispose();
  }

  void _flush() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
  }

  void _commit() {
    _flush();
    controller.commit();
  }

  void _scene(LabScene value) {
    _commit();
    setState(() {
      scene = value;
      selected = nodes.first.id;
    });
  }

  void _zoom(double factor) {
    final m = camera.value.clone();
    m.scaleByDouble(factor, factor, factor, 1);
    camera.value = m;
    setState(() {});
  }

  void _fit(Size size) {
    final scale = (size.width / labBoardSize.width).clamp(.15, 1.5);
    camera.value = Matrix4.identity()
      ..translateByDouble(
        (size.width - 960 * scale) / 2,
        (size.height - 640 * scale) / 2,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, scale, 1);
  }

  Future<void> _export() async {
    _commit();
    setState(() => exporting = true);
    try {
      final recorder = ui.PictureRecorder();
      renderer.paint(
        Canvas(recorder),
        nodes,
        controller,
        background,
        showEffects: showEffects,
        checker: false,
      );
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(960, 640);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final folder = Directory(
            '${Directory.systemTemp.path}/vectory-effects-lab',
          );
          await folder.create(recursive: true);
          final file = File(
            '${folder.path}/preview-${DateTime.now().millisecondsSinceEpoch}.png',
          );
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          await Clipboard.setData(ClipboardData(text: file.path));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('PNG guardado. Ruta copiada: ${file.path}'),
              ),
            );
          }
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo exportar: $e')));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Future<void> _copy() async {
    _flush();
    await Clipboard.setData(ClipboardData(text: controller.encode()));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ajustes del Lab copiados')));
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || data?.text == null) return;
    try {
      controller.decode(data!.text!, labNodeIds);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudieron cargar los ajustes: $e')),
        );
      }
    }
  }

  Widget _button(
    String id,
    String tooltip,
    IconData icon,
    VoidCallback? action,
  ) => IconButton(
    key: ValueKey('lab-$id'),
    tooltip: tooltip,
    onPressed: action,
    icon: Icon(icon, size: 20),
  );
  Widget _toolbar() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'Effects Lab',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          TextButton(
            key: const Key('lab-glass'),
            onPressed: () {
              _commit();
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const GlassLabScreen()),
              );
            },
            child: const Text('Cristal'),
          ),
          DropdownButton<LabScene>(
            key: const Key('lab-scene'),
            value: scene,
            onChanged: (v) {
              if (v != null) _scene(v);
            },
            items: [
              for (final s in LabScene.values)
                DropdownMenuItem(value: s, child: Text(sceneName(s))),
            ],
          ),
          DropdownButton<LabBackground>(
            key: const Key('lab-background'),
            value: background,
            onChanged: (v) {
              if (v != null) setState(() => background = v);
            },
            items: [
              for (final b in LabBackground.values)
                DropdownMenuItem(
                  value: b,
                  child: Text(switch (b) {
                    LabBackground.white => 'Fondo blanco',
                    LabBackground.light => 'Fondo claro',
                    LabBackground.dark => 'Fondo oscuro',
                    LabBackground.transparent => 'Transparente',
                  }),
                ),
            ],
          ),
          _button(
            'undo',
            'Deshacer',
            Icons.undo,
            controller.canUndo
                ? () {
                    _flush();
                    controller.undo();
                  }
                : null,
          ),
          _button(
            'redo',
            'Rehacer',
            Icons.redo,
            controller.canRedo
                ? () {
                    _flush();
                    controller.redo();
                  }
                : null,
          ),
          _button(
            'compare',
            'Comparar sin efectos',
            showEffects ? Icons.visibility : Icons.visibility_off,
            () => setState(() => showEffects = !showEffects),
          ),
          _button(
            'mobile',
            'Vista móvil',
            mobilePreview ? Icons.desktop_windows : Icons.smartphone,
            () {
              _commit();
              setState(() {
                mobilePreview = !mobilePreview;
                fitted = false;
              });
            },
          ),
          _button(
            'animate',
            animating ? 'Detener movimiento' : 'Animar escena',
            animating ? Icons.pause : Icons.play_arrow,
            () {
              setState(() => animating = !animating);
              if (animating) {
                motion.repeat();
              } else {
                motion.stop();
                motion.value = 0;
              }
            },
          ),
          _button(
            'metrics',
            'Métricas',
            Icons.speed,
            () => setState(() => diagnostics = !diagnostics),
          ),
          _button('copy', 'Copiar ajustes', Icons.copy, _copy),
          _button('paste', 'Pegar ajustes', Icons.content_paste, _paste),
          _button(
            'export',
            'Exportar PNG',
            Icons.download,
            exporting ? null : _export,
          ),
        ],
      ),
    ),
  );
  Widget _canvas() => LayoutBuilder(
    builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      if (!fitted) {
        fitted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fit(size);
        });
      }
      return Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: camera,
              constrained: false,
              minScale: .15,
              maxScale: 4,
              boundaryMargin: const EdgeInsets.all(700),
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const Key('lab-canvas'),
                  isComplex: true,
                  willChange: animating,
                  size: labBoardSize,
                  painter: LabScenePainter(
                    renderer: renderer,
                    nodes: nodes,
                    controller: controller,
                    background: background,
                    showEffects: showEffects,
                    motion: motion,
                    camera: camera,
                    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                    viewportSize: size,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Material(
              color: const Color(0xff202023),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedBuilder(
                animation: camera,
                builder: (context, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _button(
                      'zoom-out',
                      'Alejar',
                      Icons.remove,
                      () => _zoom(.8),
                    ),
                    Text(
                      '${(camera.value.getMaxScaleOnAxis() * 100).round()}%',
                    ),
                    _button('zoom-in', 'Acercar', Icons.add, () => _zoom(1.25)),
                    _button('fit', 'Encajar', Icons.fit_screen, () {
                      _fit(size);
                      setState(() {});
                    }),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
  Widget _inspector() {
    final current = controller.editingNode == selected
        ? controller.editingIndex
        : null;
    return Material(
      color: const Color(0xff1b1b1e),
      child: SingleChildScrollView(
        key: const Key('lab-inspector'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (current == null ||
                (!mobilePreview && MediaQuery.sizeOf(context).width >= 850))
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Objeto',
                      style: TextStyle(color: EditorShellStyle.muted),
                    ),
                    const SizedBox(height: 8),
                    DropdownButton<String>(
                      key: const Key('lab-object'),
                      isExpanded: true,
                      value: selected,
                      onChanged: (id) {
                        if (id == null) return;
                        _commit();
                        setState(() => selected = id);
                      },
                      items: [
                        for (final n in nodes)
                          DropdownMenuItem(value: n.id, child: Text(n.name)),
                      ],
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Sombras exteriores',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        _button(
                          'add',
                          'Añadir sombra',
                          Icons.add,
                          controller.shadows(selected).length <
                                  EffectsLabController.maximumShadows
                              ? () {
                                  _flush();
                                  controller.add(selected);
                                }
                              : null,
                        ),
                      ],
                    ),
                    for (final (i, shadow)
                        in controller.shadows(selected).indexed)
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              key: ValueKey('lab-shadow-$i'),
                              style: TextButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                backgroundColor: current == i
                                    ? const Color(0xff293448)
                                    : const Color(0xff242427),
                              ),
                              onPressed: () {
                                _flush();
                                controller.edit(selected, i);
                              },
                              child: Row(
                                children: [
                                  EditorColorSwatch(
                                    color: Color(shadow.color.value),
                                    gradient: shadow.gradient,
                                    extent: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Sombra ${i + 1} · ${switch (shadow.kind) {
                                        ShadowKind.traditional => 'Tradicional',
                                        ShadowKind.studio => 'Suelo',
                                        ShadowKind.wall => 'Pared',
                                      }}',
                                    ),
                                  ),
                                  if (!shadow.enabled)
                                    const Icon(Icons.visibility_off, size: 16),
                                ],
                              ),
                            ),
                          ),
                          _button(
                            'remove-$i',
                            'Eliminar sombra ${i + 1}',
                            Icons.close,
                            () {
                              _flush();
                              controller.remove(selected, i);
                            },
                          ),
                        ],
                      ),
                    if (controller.shadows(selected).isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Añade una sombra para empezar.',
                          style: TextStyle(color: EditorShellStyle.muted),
                        ),
                      ),
                  ],
                ),
              ),
            if (current != null)
              EditorShadowPicker(
                key: ValueKey('shadow-session-${controller.session}'),
                initialShadow: controller.shadows(selected)[current],
                number: current + 1,
                textNode: node is TextNode,
                library: library,
                onChanged: controller.preview,
                onClose: controller.commit,
                onCancel: controller.cancel,
              )
            else
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Text(
                  'Selecciona una sombra para editar sus opciones.',
                  style: TextStyle(color: EditorShellStyle.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _metrics() {
    double p95(bool raster) {
      if (timings.isEmpty) return 0;
      final values = [
        for (final t in timings)
          (raster ? t.rasterDuration : t.buildDuration).inMicroseconds,
      ]..sort();
      return values[((values.length - 1) * .95).round()] / 1000;
    }

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        'Frames: ${timings.length} · p95 build ${p95(false).toStringAsFixed(2)} ms / raster ${p95(true).toStringAsFixed(2)} ms · CPU paint ${(renderer.lastCpuUs / 1000).toStringAsFixed(2)} ms · caché ${renderer.entries}/128 · hits ${renderer.hits} / misses ${renderer.misses} · imágenes ${renderer.rasterCache.entries} / ${(renderer.rasterCache.bytes / 1048576).toStringAsFixed(1)} MiB · reutilizadas ${renderer.rasterCache.hits} / creadas ${renderer.rasterCache.misses} / bypass ${renderer.rasterCache.bypasses}',
        style: const TextStyle(fontSize: 11, color: EditorShellStyle.muted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          _flush();
          controller.undo();
        },
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): () {
          _flush();
          controller.redo();
        },
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _toolbar(),
              const Divider(height: 1),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final compact = mobilePreview || box.maxWidth < 850;
                    final content = compact
                        ? Column(
                            children: [
                              Expanded(child: _canvas()),
                              SizedBox(
                                height: (box.maxHeight * .56).clamp(0, 440),
                                child: _inspector(),
                              ),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: _canvas()),
                              const VerticalDivider(width: 1),
                              SizedBox(width: 360, child: _inspector()),
                            ],
                          );
                    return mobilePreview && box.maxWidth >= 850
                        ? Center(child: SizedBox(width: 390, child: content))
                        : content;
                  },
                ),
              ),
              if (diagnostics) _metrics(),
            ],
          ),
        ),
      ),
    ),
  );
}
