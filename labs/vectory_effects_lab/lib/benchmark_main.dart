// Autonomous profile/release entrypoint; never imported by the Lab application.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'lab_assets.dart';
import 'lab_controller.dart';
import 'lab_renderer.dart';
import 'lab_scenes.dart';

const _warmupMs = int.fromEnvironment(
  'SHADOW_BENCH_WARMUP_MS',
  defaultValue: 2000,
);
const _measureMs = int.fromEnvironment(
  'SHADOW_BENCH_MEASURE_MS',
  defaultValue: 5000,
);
const _output = String.fromEnvironment('SHADOW_BENCH_OUTPUT');
const _sceneFilter = String.fromEnvironment(
  'SHADOW_BENCH_SCENES',
  defaultValue: 'rectangle,combined,stress',
);
const _interactionFilter = String.fromEnvironment(
  'SHADOW_BENCH_INTERACTIONS',
  defaultValue: 'pan,edit',
);
const _zoomValue = String.fromEnvironment(
  'SHADOW_BENCH_ZOOM',
  defaultValue: '1',
);
final _zoom = double.parse(_zoomValue);
const _distinct = bool.fromEnvironment('SHADOW_BENCH_DISTINCT');
const _runLabel = String.fromEnvironment(
  'SHADOW_BENCH_LABEL',
  defaultValue: 'local',
);
const _commit = String.fromEnvironment(
  'SHADOW_BENCH_COMMIT',
  defaultValue: 'unrecorded',
);
String _runtimeOutput = _output;
String _runtimeLabel = _runLabel;
List<bool> _retentionModes = const [true, false];

Future<void> main(List<String> arguments) async {
  for (final argument in arguments) {
    if (argument.startsWith('--output=')) {
      _runtimeOutput = argument.substring('--output='.length);
    } else if (argument.startsWith('--label=')) {
      _runtimeLabel = argument.substring('--label='.length);
    } else if (argument == '--retained-only') {
      _retentionModes = const [true];
    }
  }
  WidgetsFlutterBinding.ensureInitialized();
  if (!_zoom.isFinite || _zoom <= 0 || _zoom > 8) {
    throw ArgumentError.value(
      _zoomValue,
      'SHADOW_BENCH_ZOOM',
      'Expected 0 < zoom <= 8',
    );
  }
  await initializeLabAssets();
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _ShadowBenchmark(),
    ),
  );
}

final class _Config {
  const _Config(this.scene, this.kind, this.retained, this.interaction);
  final LabScene scene;
  final ShadowKind kind;
  final bool retained;
  final String interaction;
  bool get editing => interaction == 'edit' || interaction == 'edit-one';
  String get label =>
      '${scene.name}/${kind.name}/${retained ? 'retained' : 'reference'}/$interaction';
  Map<String, Object> get metadata => {
    'scene': scene.name,
    'objects': labScenes[scene]!.length,
    'kind': kind.name,
    'retained': retained,
    'interaction': interaction,
    'edited_objects_per_frame': interaction == 'edit'
        ? labScenes[scene]!.length
        : interaction == 'edit-one'
        ? 1
        : 0,
    'zoom': _zoom,
    'distinct_effects': _distinct,
    'traditional_blur': 16,
    'studio_blur': 32,
    'studio_length': 96,
    'warmup_ms': _warmupMs,
    'measurement_ms': _measureMs,
  };
}

final class _Phase {
  _Phase(this.config, this.renderer, this.startWallUs, this.rssStart);
  final _Config config;
  final EffectsSceneRenderer renderer;
  final int startWallUs, rssStart;
  int? endWallUs;
  int get measureStartWallUs => startWallUs + _warmupMs * 1000;
  final timings = <ui.FrameTiming>[];
  final paints = <Map<String, int>>[];
  final controllerUpdates = <Map<String, int>>[];
  final resources = <Map<String, int>>[];
  Map<String, Object>? firstFrame;
  int? firstPaintUs;
  int rssEnd = 0;
  int cacheEntries = 0, cacheBytes = 0, cacheHits = 0, cacheMisses = 0;
  int cachePeakEntries = 0, cachePeakBytes = 0, rssPeak = 0;
  int rasterPeakEntries = 0, rasterPeakBytes = 0;
  int rasterEntries = 0, rasterBytes = 0;
  int rasterHits = 0, rasterMisses = 0, rasterBypasses = 0;
  double? requestedRasterScale;
  int _lastResourceWallUs = 0;

  void captureResources(int wall, {bool force = false}) {
    if (!force && wall - _lastResourceWallUs < 500000) return;
    _lastResourceWallUs = wall;
    final entries = renderer.entries, bytes = renderer.cacheBytes;
    final rasterEntries = renderer.rasterCache.entries;
    final rasterBytes = renderer.rasterCache.bytes;
    final rss = ProcessInfo.currentRss;
    cachePeakEntries = math.max(cachePeakEntries, entries);
    cachePeakBytes = math.max(cachePeakBytes, bytes);
    rasterPeakEntries = math.max(rasterPeakEntries, rasterEntries);
    rasterPeakBytes = math.max(rasterPeakBytes, rasterBytes);
    rssPeak = math.max(rssPeak, rss);
    resources.add({
      'wall_us': wall,
      'cache_entries': entries,
      'cache_approximate_bytes': bytes,
      'raster_cache_entries': rasterEntries,
      'raster_cache_bytes': rasterBytes,
      'rss_bytes': rss,
    });
  }

  Map<String, Object?> report() {
    timings.sort(
      (a, b) => a
          .timestampInMicroseconds(ui.FramePhase.vsyncStart)
          .compareTo(b.timestampInMicroseconds(ui.FramePhase.vsyncStart)),
    );
    final intervals = <double>[
      for (var i = 1; i < timings.length; i++)
        (timings[i].timestampInMicroseconds(ui.FramePhase.vsyncStart) -
                timings[i - 1].timestampInMicroseconds(
                  ui.FramePhase.vsyncStart,
                )) /
            1000,
    ];
    final pipeline = <double>[
      for (final t in timings)
        math.max(
              t.buildDuration.inMicroseconds,
              t.rasterDuration.inMicroseconds,
            ) /
            1000,
    ];
    return {
      ...config.metadata,
      'start_wall_us': startWallUs,
      'end_wall_us': endWallUs,
      'cold_paint_cpu_ms': firstPaintUs == null ? null : firstPaintUs! / 1000,
      'first_native_frame': firstFrame,
      'frames': timings.length,
      'build_ms': _summary([
        for (final t in timings) t.buildDuration.inMicroseconds / 1000,
      ]),
      'raster_ms': _summary([
        for (final t in timings) t.rasterDuration.inMicroseconds / 1000,
      ]),
      'pipeline_ms': _summary(pipeline),
      'total_span_ms': _summary([
        for (final t in timings) t.totalSpan.inMicroseconds / 1000,
      ]),
      'vsync_interval_ms': _summary(intervals),
      'cpu_paint_ms': _summary([for (final p in paints) p['cpu_us']! / 1000]),
      'controller_update_cpu_ms': _summary([
        for (final update in controllerUpdates) update['cpu_us']! / 1000,
      ]),
      'pipeline_over_16_667_ms': pipeline.where((v) => v > 1000 / 60).length,
      'pipeline_over_8_333_ms': pipeline.where((v) => v > 1000 / 120).length,
      'rss_start_bytes': rssStart,
      'rss_end_bytes': rssEnd,
      'cache_entries': cacheEntries,
      'cache_approximate_bytes': cacheBytes,
      'cache_hits': cacheHits,
      'cache_misses': cacheMisses,
      'cache_sampled_peak_entries': cachePeakEntries,
      'cache_sampled_peak_approximate_bytes': cachePeakBytes,
      'rss_sampled_peak_bytes': math.max(rssPeak, rssStart),
      'requested_raster_scale': requestedRasterScale,
      'raster_cache_entries': rasterEntries,
      'raster_cache_bytes': rasterBytes,
      'raster_cache_byte_limit': renderer.rasterCache.byteLimit,
      'raster_cache_hits': rasterHits,
      'raster_cache_misses': rasterMisses,
      'raster_cache_bypasses': rasterBypasses,
      'raster_cache_sampled_peak_entries': rasterPeakEntries,
      'raster_cache_sampled_peak_bytes': rasterPeakBytes,
      'raw_cpu_paints': paints,
      'raw_controller_updates': controllerUpdates,
      'raw_resource_samples': resources,
      'raw_frames': [for (final t in timings) _frame(t)],
    };
  }
}

final class _ShadowBenchmark extends StatefulWidget {
  const _ShadowBenchmark();
  @override
  State<_ShadowBenchmark> createState() => _ShadowBenchmarkState();
}

final class _ShadowBenchmarkState extends State<_ShadowBenchmark>
    with SingleTickerProviderStateMixin {
  final controller = EffectsLabController();
  final repaint = ValueNotifier<double>(0);
  late final Ticker ticker = createTicker(_tick);
  late final configurations = [
    for (final scene in [
      LabScene.rectangle,
      LabScene.combined,
      LabScene.stress,
    ])
      if (_sceneFilter.split(',').contains(scene.name))
        // Preserve the recorded floor comparison matrix. Wall needs its own
        // visual acceptance and native measurements before extending reports.
        for (final kind in [ShadowKind.traditional, ShadowKind.studio])
          for (final retained in _retentionModes)
            for (final interaction in ['pan', 'edit', 'edit-one'])
              if (_interactionFilter.split(',').contains(interaction))
                _Config(scene, kind, retained, interaction),
  ];
  final phases = <_Phase>[];
  _Phase? active;
  int index = -1;
  bool draining = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_timings);
    WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  OuterShadow _effect(_Config config, double time, {int index = 0}) =>
      OuterShadow(
        kind: config.kind,
        projection: ShadowProjection(
          length: 96,
          elevation: 2,
          angle:
              (config.editing ? math.sin(time) * 15 : 0) +
              (_distinct ? index * .1 : 0),
        ),
        color: const ArgbColor(0x66000000),
        offset: Vec2(
          (config.editing ? math.sin(time) * 24 : 0) +
              (_distinct ? index * .2 : 0),
          12,
        ),
        blur: config.kind == ShadowKind.studio ? 32 : 16,
      );

  void _setEffects(_Config config, double time) {
    for (final (index, node) in labScenes[config.scene]!.indexed) {
      controller.edit(node.id, 0);
      controller.preview(_effect(config, time, index: index));
      controller.commit();
    }
  }

  void _next() {
    index++;
    if (index >= configurations.length) {
      unawaited(_finish());
      return;
    }
    final config = configurations[index];
    _setEffects(config, 0);
    if (config.interaction == 'edit-one') {
      // Match one open property gesture: previews share a single undo session.
      controller.edit(labScenes[config.scene]!.first.id, 0);
    }
    final phase = _Phase(
      config,
      EffectsSceneRenderer(),
      DateTime.now().microsecondsSinceEpoch,
      ProcessInfo.currentRss,
    );
    phases.add(phase);
    setState(() {
      active = phase;
      draining = false;
    });
    // Metadata only; each frame's native metrics are retained in JSON.
    stdout.writeln(
      'shadow benchmark ${index + 1}/${configurations.length}: ${config.label}',
    );
    ticker.start();
  }

  void _tick(Duration elapsed) {
    final phase = active;
    if (phase == null || draining) return;
    final time = elapsed.inMicroseconds / 1000000;
    if (elapsed.inMilliseconds >= _warmupMs + _measureMs) {
      ticker.stop();
      phase.endWallUs = DateTime.now().microsecondsSinceEpoch;
      phase.rssEnd = ProcessInfo.currentRss;
      phase.cacheEntries = phase.renderer.entries;
      phase.cacheBytes = phase.renderer.cacheBytes;
      phase.cacheHits = phase.renderer.hits;
      phase.cacheMisses = phase.renderer.misses;
      phase.rasterEntries = phase.renderer.rasterCache.entries;
      phase.rasterBytes = phase.renderer.rasterCache.bytes;
      phase.rasterHits = phase.renderer.rasterCache.hits;
      phase.rasterMisses = phase.renderer.rasterCache.misses;
      phase.rasterBypasses = phase.renderer.rasterCache.bypasses;
      phase.captureResources(phase.endWallUs!, force: true);
      controller.commit();
      draining = true;
      // FrameTiming is delivered in batches; drain before disposing pictures.
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 1000), () {
          phase.renderer.dispose();
          if (mounted) _next();
        }),
      );
      return;
    }
    var controllerUs = 0;
    if (phase.config.editing) {
      final watch = Stopwatch()..start();
      if (phase.config.interaction == 'edit-one') {
        controller.preview(_effect(phase.config, time));
      } else {
        _setEffects(phase.config, time);
      }
      watch.stop();
      controllerUs = watch.elapsedMicroseconds;
    }
    final wall = DateTime.now().microsecondsSinceEpoch;
    if (wall >= phase.measureStartWallUs) {
      phase.controllerUpdates.add({'wall_us': wall, 'cpu_us': controllerUs});
    }
    repaint.value = time;
  }

  void _timings(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      final wall = timing.timestampInMicroseconds(
        ui.FramePhase.rasterFinishWallTime,
      );
      for (final phase in phases.reversed) {
        if (wall < phase.startWallUs ||
            (phase.endWallUs != null && wall > phase.endWallUs!)) {
          continue;
        }
        phase.firstFrame ??= _frame(timing);
        if (wall >= phase.measureStartWallUs) phase.timings.add(timing);
        break;
      }
    }
  }

  Future<void> _finish() async {
    final view = ui.PlatformDispatcher.instance.views.first;
    final refresh = view.display.refreshRate;
    final report = {
      'metric_version': 1,
      'harness_version': 2,
      'retention_modes': _retentionModes,
      'label': _runtimeLabel,
      'commit': _commit,
      'captured_at_utc': DateTime.now().toUtc().toIso8601String(),
      'mode': kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug',
      'platform': Platform.operatingSystem,
      'os_version': Platform.operatingSystemVersion,
      'dart': Platform.version,
      'physical_size': {
        'width': view.physicalSize.width,
        'height': view.physicalSize.height,
      },
      'device_pixel_ratio': view.devicePixelRatio,
      'display_refresh_hz': refresh,
      'board_document_units': {'width': 960, 'height': 640},
      'rss_peak_bytes': ProcessInfo.maxRss,
      'limitations': [
        'FrameTiming raster duration is engine raster work, not isolated GPU timestamps.',
        'Vsync intervals are engine scheduling intervals, not measured display presentation.',
        'Cold timing means the first frame of a new renderer; GPU caches survive phase changes.',
        'Edit invalidates all visible effects using edit/preview/commit per object and frame; edit-one previews one open controller session.',
        'Resource peaks are sampled at 500ms intervals plus first/last paint; brief allocation spikes can occur between samples.',
        'No pointer-to-display latency or sustained 10-minute memory stability is measured.',
        'RSS spans phases in one process; allocator/GPU caches survive renderer disposal.',
      ],
      'phases': [for (final phase in phases) phase.report()],
    };
    final path = _runtimeOutput.isNotEmpty
        ? _runtimeOutput
        : '${Directory.systemTemp.path}/vectory-effects-lab/studio-benchmark-${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(report),
    );
    stdout.writeln('shadow benchmark report: ${file.absolute.path}');
    // This entrypoint owns this process. It never locates or closes the user Lab.
    exit(
      phases.isNotEmpty && phases.every((p) => p.timings.isNotEmpty) ? 0 : 2,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_timings);
    ticker.dispose();
    controller.dispose();
    repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff252529),
    body: Center(
      child: FittedBox(
        child: SizedBox(
          width: 960,
          height: 640,
          child: active == null
              ? const SizedBox.shrink()
              : CustomPaint(
                  painter: _BenchmarkPainter(active!, controller, repaint),
                ),
        ),
      ),
    ),
  );
}

final class _BenchmarkPainter extends CustomPainter {
  _BenchmarkPainter(this.phase, this.controller, this.motion)
    : super(repaint: motion);
  final _Phase phase;
  final EffectsLabController controller;
  final ValueNotifier<double> motion;
  @override
  void paint(Canvas canvas, Size size) {
    if (phase.endWallUs != null) return;
    final view = ui.PlatformDispatcher.instance.views.first;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final fittedScale = math.min(
      logicalSize.width / 960,
      logicalSize.height / 640,
    );
    phase.requestedRasterScale = phase.config.retained
        ? view.devicePixelRatio * fittedScale * _zoom
        : null;
    canvas.save();
    canvas.translate(480, 320);
    canvas.scale(_zoom);
    canvas.translate(-480, -320);
    phase.renderer.paint(
      canvas,
      labScenes[phase.config.scene]!,
      controller,
      LabBackground.light,
      checker: false,
      retained: phase.config.retained,
      rasterScale: phase.requestedRasterScale,
      visibleBounds: Rect.fromCenter(
        center: const Offset(480, 320),
        width: logicalSize.width / fittedScale / _zoom,
        height: logicalSize.height / fittedScale / _zoom,
      ),
      movement: phase.config.interaction == 'pan' ? motion.value : 0,
    );
    canvas.restore();
    final wall = DateTime.now().microsecondsSinceEpoch;
    phase.captureResources(wall);
    phase.firstPaintUs ??= phase.renderer.lastCpuUs;
    if (wall >= phase.measureStartWallUs) {
      phase.paints.add({'wall_us': wall, 'cpu_us': phase.renderer.lastCpuUs});
    }
  }

  @override
  bool shouldRepaint(_BenchmarkPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

Map<String, Object> _frame(ui.FrameTiming t) => {
  'vsync_start_us': t.timestampInMicroseconds(ui.FramePhase.vsyncStart),
  'raster_finish_wall_us': t.timestampInMicroseconds(
    ui.FramePhase.rasterFinishWallTime,
  ),
  'build_us': t.buildDuration.inMicroseconds,
  'raster_us': t.rasterDuration.inMicroseconds,
  'total_us': t.totalSpan.inMicroseconds,
};

Map<String, num> _summary(List<double> values) {
  values.sort();
  double percentile(double p) =>
      values.isEmpty ? 0 : values[((values.length - 1) * p).round()];
  return {
    'samples': values.length,
    'p50': percentile(.5),
    'p95': percentile(.95),
    'p99': percentile(.99),
    'max': values.isEmpty ? 0 : values.last,
  };
}
