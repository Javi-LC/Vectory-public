// Isolated release harness. Never imported by the interactive Lab.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'glass_lab_renderer.dart';
import 'lab_assets.dart';

String output = '';
bool textMode = false;
const warmupMs = 2000, measureMs = 5000;
Future<void> main(List<String> arguments) async {
  for (final arg in arguments) {
    if (arg == '--text') textMode = true;
    if (arg.startsWith('--output=')) output = arg.substring(9);
  }
  WidgetsFlutterBinding.ensureInitialized();
  await initializeLabAssets();
  final program = await ui.FragmentProgram.fromAsset(
    'packages/vectory/shaders/liquid_glass.frag',
  );
  runApp(MaterialApp(home: GlassBenchmark(program: program)));
}

Map<String, double> summary(Iterable<double> values) {
  final sorted = values.toList()..sort();
  if (sorted.isEmpty) return {};
  double p(double q) => sorted[(q * (sorted.length - 1)).ceil()];
  return {'p50': p(.5), 'p95': p(.95), 'p99': p(.99), 'max': sorted.last};
}

final class Phase {
  Phase(this.name, this.renderer)
    : start = DateTime.now().microsecondsSinceEpoch;
  final String name;
  final GlassLabRenderer renderer;
  final int start;
  int? end;
  final frames = <ui.FrameTiming>[], paints = <Map<String, int>>[];
  final resources = <Map<String, int>>[];
  int lastResource = 0, finalBytes = 0, finalSurfaceBytes = 0;
  Map<String, Object?> report() {
    final pipeline = frames
        .map(
          (t) =>
              math.max(
                t.buildDuration.inMicroseconds,
                t.rasterDuration.inMicroseconds,
              ) /
              1000,
        )
        .toList();
    final times =
        frames
            .map((t) => t.timestampInMicroseconds(ui.FramePhase.vsyncStart))
            .toList()
          ..sort();
    return {
      'interaction': name,
      'start_wall_us': start,
      'end_wall_us': end,
      'frames': frames.length,
      'build_ms': summary(
        frames.map((t) => t.buildDuration.inMicroseconds / 1000),
      ),
      'raster_ms': summary(
        frames.map((t) => t.rasterDuration.inMicroseconds / 1000),
      ),
      'pipeline_ms': summary(pipeline),
      'paint_cpu_ms': summary(paints.map((p) => p['cpu_us']! / 1000)),
      'vsync_interval_ms': summary([
        for (var i = 1; i < times.length; i++) (times[i] - times[i - 1]) / 1000,
      ]),
      'pipeline_over_16_667_ms': pipeline.where((v) => v > 1000 / 60).length,
      'pipeline_over_8_333_ms': pipeline.where((v) => v > 1000 / 120).length,
      'cache_generations': renderer.backdrop.generations,
      'cache_hits': renderer.backdrop.hits,
      'cache_final_bytes': finalBytes,
      'surface_final_bytes': finalSurfaceBytes,
      'surface_generations': renderer.surfaceGenerations,
      'last_error': renderer.lastError?.toString(),
      'raw_resources': resources,
      'raw_paints': paints,
      'raw_frames': [
        for (final t in frames)
          {
            'vsync_start_us': t.timestampInMicroseconds(
              ui.FramePhase.vsyncStart,
            ),
            'raster_finish_wall_us': t.timestampInMicroseconds(
              ui.FramePhase.rasterFinishWallTime,
            ),
            'build_us': t.buildDuration.inMicroseconds,
            'raster_us': t.rasterDuration.inMicroseconds,
            'total_us': t.totalSpan.inMicroseconds,
          },
      ],
    };
  }
}

final class GlassBenchmark extends StatefulWidget {
  const GlassBenchmark({required this.program, super.key});
  final ui.FragmentProgram program;
  @override
  State<GlassBenchmark> createState() => _GlassBenchmarkState();
}

final class _GlassBenchmarkState extends State<GlassBenchmark>
    with SingleTickerProviderStateMixin {
  final phases = <Phase>[];
  final clock = Stopwatch()..start();
  late final Ticker ticker;
  Phase? active;
  int index = -1;
  double time = 0;
  Timer? phaseTimer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(timings);
    ticker = createTicker(
      (_) => setState(() => time = clock.elapsedMicroseconds / 1e6),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => next());
  }

  void timings(List<ui.FrameTiming> values) {
    for (final t in values) {
      final wall = t.timestampInMicroseconds(
        ui.FramePhase.rasterFinishWallTime,
      );
      for (final phase in phases) {
        if (wall >= phase.start + warmupMs * 1000 &&
            wall <= (phase.end ?? 0x7fffffffffffffff)) {
          phase.frames.add(t);
          break;
        }
      }
    }
  }

  void next() {
    if (active case final phase?) {
      phase.end = DateTime.now().microsecondsSinceEpoch;
      phase.finalBytes = phase.renderer.backdrop.bytes;
      phase.finalSurfaceBytes = phase.renderer.surfaceBytes;
      phase.renderer.dispose();
    }
    ticker.stop();
    index++;
    if (index >= (textMode ? 5 : 4)) {
      setState(() => active = null);
      phaseTimer = Timer(const Duration(seconds: 1), () => unawaited(finish()));
      return;
    }
    final phase = Phase(
      ['light', 'background-pan', 'blur-edit', 'zoom', 'object-drag'][index],
      GlassLabRenderer(widget.program),
    );
    phases.add(phase);
    setState(() => active = phase);
    ticker.start();
    phaseTimer = Timer(
      const Duration(milliseconds: warmupMs + measureMs),
      next,
    );
  }

  Future<void> finish() async {
    final view = ui.PlatformDispatcher.instance.views.first;
    final file = File(
      output.isEmpty
          ? '${Directory.systemTemp.path}/vectory-glass-benchmark.json'
          : output,
    );
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'glass_harness_version': 2,
        'mode': kReleaseMode
            ? 'release'
            : kProfileMode
            ? 'profile'
            : 'debug',
        'captured_at_utc': DateTime.now().toUtc().toIso8601String(),
        'os': Platform.operatingSystemVersion,
        'dart': Platform.version,
        'physical_width': view.physicalSize.width,
        'physical_height': view.physicalSize.height,
        'device_pixel_ratio': view.devicePixelRatio,
        'display_refresh_hz': view.display.refreshRate,
        'scene': textMode
            ? 'Inter Bold GLASS, fitted vector outlines, over vector text/grid/8 ellipses; 960x640 board'
            : 'one 360x300 r56 glass over vector text/grid/8 ellipses; 960x640 board',
        'text_mode': textMode,
        'warmup_ms': warmupMs,
        'measure_ms': measureMs,
        'rss_peak_bytes': ProcessInfo.maxRss,
        'limitations': [
          'Engine raster duration is not hardware GPU time or presentation.',
          'Single process, four phases, one glass. Not ten-minute memory/thermal validation.',
          'No input latency or Android physical evidence. Filter scratch not in cache bytes.',
          'The native view may occlude the zoomed board; repaint cost includes camera transform.',
        ],
        'phases': phases.map((p) => p.report()).toList(),
      }),
    );
    exit(0);
  }

  @override
  void dispose() {
    phaseTimer?.cancel();
    ticker.dispose();
    WidgetsBinding.instance.removeTimingsCallback(timings);
    active?.renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff242429),
    body: active == null
        ? const Center(child: Text('Finalizando…'))
        : Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: BenchmarkPainter(
                    active!,
                    time,
                    MediaQuery.devicePixelRatioOf(context),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                top: 16,
                child: Text(
                  'Cristal: ${active!.name}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
  );
}

final class BenchmarkPainter extends CustomPainter {
  const BenchmarkPainter(this.phase, this.time, this.dpr);
  final Phase phase;
  final double time, dpr;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = phase.name == 'zoom' ? 1.2 + math.sin(time) * .7 : 1.0;
    canvas.save();
    try {
      canvas.translate(
        (size.width - 960 * scale) / 2,
        (size.height - 640 * scale) / 2,
      );
      canvas.scale(scale);
      phase.renderer.paint(
        canvas,
        material: phase.name == 'blur-edit'
            ? GlassMaterial.regular.copyWith(blur: 12 + math.sin(time * 2) * 8)
            : GlassMaterial.regular,
        shape: textMode ? GlassShape.text : GlassShape.card,
        position: phase.name == 'object-drag'
            ? Offset(math.sin(time) * 100, math.cos(time) * 65)
            : Offset.zero,
        scale: scale * dpr,
        movement: phase.name == 'background-pan' ? time : 0,
        light: Offset(math.cos(time), math.sin(time)),
      );
    } finally {
      canvas.restore();
    }
    final wall = DateTime.now().microsecondsSinceEpoch;
    if (wall >= phase.start + warmupMs * 1000) {
      phase.paints.add({'wall_us': wall, 'cpu_us': phase.renderer.lastCpuUs});
    }
    if (wall - phase.lastResource >= 250000) {
      phase.lastResource = wall;
      phase.resources.add({
        'wall_us': wall,
        'rss_bytes': ProcessInfo.currentRss,
        'cache_bytes': phase.renderer.backdrop.bytes,
        'surface_bytes': phase.renderer.surfaceBytes,
        'cache_generations': phase.renderer.backdrop.generations,
        'cache_hits': phase.renderer.backdrop.hits,
      });
    }
  }

  @override
  bool shouldRepaint(BenchmarkPainter old) => true;
}
