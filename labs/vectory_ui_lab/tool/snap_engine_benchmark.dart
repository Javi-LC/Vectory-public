import 'dart:io';
import 'dart:math' as math;

import 'package:vectory_ui_lab/snapping/snap_engine.dart';

/// Diagnostic microbenchmark, not a frame-pacing claim. Profile the real
/// editor on Android and Windows before integrating this prototype.
void main() {
  final targets = <SnapTarget>[
    for (var row = 0; row < 40; row++)
      for (var column = 0; column < 50; column++)
        SnapTarget(
          id: '$row:$column',
          bounds: SnapRect(column * 95.0, row * 76.0, 54, 42),
        ),
  ];
  final snap = const SnapEngine().begin(
    canvas: const SnapRect(0, 0, 4800, 3200),
    targets: targets,
    selectedIds: const {'selected'},
    zoom: 1,
  );
  final stopwatch = Stopwatch();
  final durations = <int>[];
  var maxTargets = 0;
  var maxCandidates = 0;
  for (var i = 0; i < 12000; i++) {
    final proposed = SnapRect(
      2000 + math.sin(i / 17) * 90,
      1200 + math.cos(i / 29) * 70,
      120,
      80,
    );
    stopwatch
      ..reset()
      ..start();
    final result = snap.move(proposed);
    stopwatch.stop();
    if (i >= 2000) durations.add(stopwatch.elapsedMicroseconds);
    maxTargets = math.max(maxTargets, result.metrics.targetsExamined);
    maxCandidates = math.max(maxCandidates, result.metrics.candidates);
  }
  durations.sort();
  stdout.writeln('2000 targets; 2000 warm-up + 10000 measured moves');
  stdout.writeln(
    'resolve µs: p50=${durations[durations.length ~/ 2]}, '
    'p95=${durations[(durations.length * .95).floor()]}, '
    'p99=${durations[(durations.length * .99).floor()]}, '
    'max=${durations.last}',
  );
  stdout.writeln('max targets queried=$maxTargets; max candidates=$maxCandidates');
}
