import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

class FrameSample {
  const FrameSample({
    required this.vsyncStartUs,
    required this.rasterFinishWallUs,
    required this.buildMs,
    required this.rasterMs,
    required this.totalMs,
  });

  final int vsyncStartUs;
  final int rasterFinishWallUs;
  final double buildMs;
  final double rasterMs;
  final double totalMs;
  double get pipelineMs => buildMs > rasterMs ? buildMs : rasterMs;
}

class FrameMetricsSnapshot {
  const FrameMetricsSnapshot({
    required this.frameCount,
    required this.totalP50,
    required this.totalP95,
    required this.totalP99,
    required this.totalMaximum,
    required this.buildP95,
    required this.buildP99,
    required this.rasterP95,
    required this.rasterP99,
    required this.pipelineP95,
    required this.pipelineP99,
    required this.pipelineOver120Hz,
    required this.pipelineOver60Hz,
    required this.frameIntervalCount,
    required this.frameIntervalP50,
    required this.frameIntervalP95,
    required this.frameIntervalP99,
    required this.frameIntervalMaximum,
    required this.frameIntervalsOver120Hz,
    required this.frameIntervalsOver60Hz,
    required this.rssMb,
  });

  final int frameCount;
  final double totalP50;
  final double totalP95;
  final double totalP99;
  final double totalMaximum;
  final double buildP95;
  final double buildP99;
  final double rasterP95;
  final double rasterP99;
  final double pipelineP95;
  final double pipelineP99;
  final int pipelineOver120Hz;
  final int pipelineOver60Hz;
  final int frameIntervalCount;
  final double frameIntervalP50;
  final double frameIntervalP95;
  final double frameIntervalP99;
  final double frameIntervalMaximum;
  final int frameIntervalsOver120Hz;
  final int frameIntervalsOver60Hz;
  final double rssMb;
}

class FrameWindowMetrics {
  const FrameWindowMetrics({
    required this.frameCount,
    required this.buildP95,
    required this.rasterP95,
    required this.pipelineP95,
    required this.pipelineP99,
    required this.pipelineMaximum,
    required this.totalMaximum,
    required this.frameIntervalMaximum,
  });

  final int frameCount;
  final double buildP95;
  final double rasterP95;
  final double pipelineP95;
  final double pipelineP99;
  final double pipelineMaximum;
  final double totalMaximum;
  final double frameIntervalMaximum;
}

class RefreshRateMetrics {
  const RefreshRateMetrics({
    required this.refreshPeriodMs,
    required this.pipelineFramesOverBudget,
    required this.frameIntervalsOverOneMissedRefresh,
    required this.frameIntervalsOverTwoMissedRefreshes,
    required this.frameIntervalMaximumPeriods,
  });

  factory RefreshRateMetrics.fromValues({
    required double refreshHz,
    required Iterable<double> pipelineMs,
    required Iterable<double> frameIntervalsMs,
  }) {
    if (!refreshHz.isFinite || refreshHz <= 0) {
      throw ArgumentError.value(refreshHz, 'refreshHz', 'must be positive');
    }
    final period = 1000 / refreshHz;
    final intervals = frameIntervalsMs.toList();
    final maximum = intervals.isEmpty ? 0.0 : intervals.reduce(math.max);
    return RefreshRateMetrics(
      refreshPeriodMs: period,
      pipelineFramesOverBudget: pipelineMs
          .where((value) => value > period)
          .length,
      frameIntervalsOverOneMissedRefresh: intervals
          .where((value) => value > period * 1.5)
          .length,
      frameIntervalsOverTwoMissedRefreshes: intervals
          .where((value) => value > period * 2.5)
          .length,
      frameIntervalMaximumPeriods: maximum / period,
    );
  }

  final double refreshPeriodMs;
  final int pipelineFramesOverBudget;
  final int frameIntervalsOverOneMissedRefresh;
  final int frameIntervalsOverTwoMissedRefreshes;
  final double frameIntervalMaximumPeriods;
}

class InputLatencyMetrics {
  const InputLatencyMetrics({
    required this.eventCount,
    required this.sampleCount,
    required this.unmatchedEventCount,
    required this.p50Ms,
    required this.p95Ms,
    required this.p99Ms,
    required this.maximumMs,
  });

  factory InputLatencyMetrics.fromWallTimes({
    required Iterable<int> inputWallTimesUs,
    required Iterable<int> rasterFinishWallTimesUs,
  }) {
    final inputs = inputWallTimesUs.toList()..sort();
    final finishes = rasterFinishWallTimesUs.toList()..sort();
    final latencies = <double>[];
    var unmatched = 0;
    for (final input in inputs) {
      var low = 0;
      var high = finishes.length;
      while (low < high) {
        final middle = low + ((high - low) >> 1);
        if (finishes[middle] < input) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      if (low == finishes.length) {
        unmatched++;
      } else {
        latencies.add((finishes[low] - input) / 1000);
      }
    }
    latencies.sort();
    double percentile(double value) {
      if (latencies.isEmpty) return 0;
      final index = ((latencies.length - 1) * value).round();
      return latencies[index];
    }

    return InputLatencyMetrics(
      eventCount: inputs.length,
      sampleCount: latencies.length,
      unmatchedEventCount: unmatched,
      p50Ms: percentile(0.50),
      p95Ms: percentile(0.95),
      p99Ms: percentile(0.99),
      maximumMs: latencies.isEmpty ? 0 : latencies.last,
    );
  }

  final int eventCount;
  final int sampleCount;
  final int unmatchedEventCount;
  final double p50Ms;
  final double p95Ms;
  final double p99Ms;
  final double maximumMs;
}

class FrameMetrics extends ChangeNotifier {
  FrameMetrics({this.enableLiveUpdates = true});

  final bool enableLiveUpdates;
  final List<FrameSample> _samples = [];
  Timer? _refreshTimer;
  bool _recording = false;
  int? _minimumWallTimeUs;
  int? _maximumWallTimeUs;

  bool get recording => _recording;

  set recording(bool value) {
    if (_recording == value) return;
    _recording = value;
    _notifyIfLive();
  }

  void start() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    if (enableLiveUpdates) {
      _refreshTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        notifyListeners();
      });
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final vsyncStartUs = timing.timestampInMicroseconds(
        ui.FramePhase.vsyncStart,
      );
      final rasterFinishWallUs = timing.timestampInMicroseconds(
        ui.FramePhase.rasterFinishWallTime,
      );
      final minimum = _minimumWallTimeUs;
      final maximum = _maximumWallTimeUs;
      if (minimum == null || rasterFinishWallUs <= minimum) continue;
      if (maximum != null && rasterFinishWallUs > maximum) continue;
      _samples.add(
        FrameSample(
          vsyncStartUs: vsyncStartUs,
          rasterFinishWallUs: rasterFinishWallUs,
          buildMs: timing.buildDuration.inMicroseconds / 1000,
          rasterMs: timing.rasterDuration.inMicroseconds / 1000,
          totalMs: timing.totalSpan.inMicroseconds / 1000,
        ),
      );
    }
  }

  void reset() {
    _samples.clear();
    _minimumWallTimeUs = null;
    _maximumWallTimeUs = null;
    _notifyIfLive();
  }

  void beginMeasurement() {
    _samples.clear();
    _minimumWallTimeUs = DateTime.now().microsecondsSinceEpoch;
    _maximumWallTimeUs = null;
    recording = true;
  }

  void endMeasurement() {
    _maximumWallTimeUs = DateTime.now().microsecondsSinceEpoch;
    final maximum = _maximumWallTimeUs!;
    _samples.removeWhere((sample) => sample.rasterFinishWallUs > maximum);
    recording = false;
  }

  FrameMetricsSnapshot get snapshot {
    final build = _sorted((sample) => sample.buildMs);
    final raster = _sorted((sample) => sample.rasterMs);
    final total = _sorted((sample) => sample.totalMs);
    final pipeline = _sorted((sample) => sample.pipelineMs);
    final frameIntervals = _frameIntervals()..sort();
    return FrameMetricsSnapshot(
      frameCount: _samples.length,
      totalP50: _percentile(total, 0.50),
      totalP95: _percentile(total, 0.95),
      totalP99: _percentile(total, 0.99),
      totalMaximum: total.isEmpty ? 0 : total.last,
      buildP95: _percentile(build, 0.95),
      buildP99: _percentile(build, 0.99),
      rasterP95: _percentile(raster, 0.95),
      rasterP99: _percentile(raster, 0.99),
      pipelineP95: _percentile(pipeline, 0.95),
      pipelineP99: _percentile(pipeline, 0.99),
      pipelineOver120Hz: pipeline.where((value) => value > 8.33).length,
      pipelineOver60Hz: pipeline.where((value) => value > 16.67).length,
      frameIntervalCount: frameIntervals.length,
      frameIntervalP50: _percentile(frameIntervals, 0.50),
      frameIntervalP95: _percentile(frameIntervals, 0.95),
      frameIntervalP99: _percentile(frameIntervals, 0.99),
      frameIntervalMaximum: frameIntervals.isEmpty ? 0 : frameIntervals.last,
      frameIntervalsOver120Hz: frameIntervals
          .where((value) => value > 8.33)
          .length,
      frameIntervalsOver60Hz: frameIntervals
          .where((value) => value > 16.67)
          .length,
      rssMb: ProcessInfo.currentRss / (1024 * 1024),
    );
  }

  FrameWindowMetrics snapshotForWallWindow({
    required int startWallTimeUs,
    required int endWallTimeUs,
  }) {
    final samples = _samples
        .where(
          (sample) =>
              sample.rasterFinishWallUs >= startWallTimeUs &&
              sample.rasterFinishWallUs <= endWallTimeUs,
        )
        .toList();
    final build = samples.map((sample) => sample.buildMs).toList()..sort();
    final raster = samples.map((sample) => sample.rasterMs).toList()..sort();
    final pipeline = samples.map((sample) => sample.pipelineMs).toList()
      ..sort();
    final total = samples.map((sample) => sample.totalMs).toList()..sort();
    final timestamps = samples.map((sample) => sample.vsyncStartUs).toList()
      ..sort();
    var maximumInterval = 0.0;
    for (var index = 1; index < timestamps.length; index++) {
      maximumInterval = math.max(
        maximumInterval,
        (timestamps[index] - timestamps[index - 1]) / 1000,
      );
    }
    return FrameWindowMetrics(
      frameCount: samples.length,
      buildP95: _percentile(build, 0.95),
      rasterP95: _percentile(raster, 0.95),
      pipelineP95: _percentile(pipeline, 0.95),
      pipelineP99: _percentile(pipeline, 0.99),
      pipelineMaximum: pipeline.isEmpty ? 0 : pipeline.last,
      totalMaximum: total.isEmpty ? 0 : total.last,
      frameIntervalMaximum: maximumInterval,
    );
  }

  RefreshRateMetrics refreshRateMetrics(double refreshHz) {
    return RefreshRateMetrics.fromValues(
      refreshHz: refreshHz,
      pipelineMs: _samples.map((sample) => sample.pipelineMs),
      frameIntervalsMs: _frameIntervals(),
    );
  }

  InputLatencyMetrics inputLatencyMetrics(Iterable<int> inputWallTimesUs) {
    return InputLatencyMetrics.fromWallTimes(
      inputWallTimesUs: inputWallTimesUs,
      rasterFinishWallTimesUs: _samples.map(
        (sample) => sample.rasterFinishWallUs,
      ),
    );
  }

  List<double> _sorted(double Function(FrameSample sample) select) {
    return _samples.map(select).toList()..sort();
  }

  List<double> _frameIntervals() {
    final timestamps = _samples.map((sample) => sample.vsyncStartUs).toList()
      ..sort();
    final intervals = <double>[];
    for (var index = 1; index < timestamps.length; index++) {
      final elapsedUs = timestamps[index] - timestamps[index - 1];
      if (elapsedUs > 0) intervals.add(elapsedUs / 1000);
    }
    return intervals;
  }

  String buildReport({
    required int fixtureCount,
    required String variant,
    Map<String, Object?> environment = const {},
  }) {
    final value = snapshot;
    final measurementWindowMs =
        _minimumWallTimeUs == null || _maximumWallTimeUs == null
        ? 0.0
        : (_maximumWallTimeUs! - _minimumWallTimeUs!) / 1000;
    final finishTimes =
        _samples.map((sample) => sample.rasterFinishWallUs).toList()..sort();
    final sampleFinishSpanMs = finishTimes.length < 2
        ? 0.0
        : (finishTimes.last - finishTimes.first) / 1000;
    final refreshHz = double.tryParse(
      environment['display_refresh_hz']?.toString() ?? '',
    );
    final refresh = refreshHz != null && refreshHz.isFinite && refreshHz > 0
        ? refreshRateMetrics(refreshHz)
        : null;
    return <String>[
      'Vectory Flutter canvas benchmark',
      'metric_version=11',
      'captured_at=${DateTime.now().toUtc().toIso8601String()}',
      'platform=${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      for (final entry in environment.entries)
        '${entry.key}=${entry.value.toString().replaceAll(RegExp(r'[\r\n]+'), ' ')}',
      'variant=$variant',
      'fixture_objects=$fixtureCount',
      'measurement_window_ms=${measurementWindowMs.toStringAsFixed(3)}',
      'sample_finish_span_ms=${sampleFinishSpanMs.toStringAsFixed(3)}',
      'frames=${value.frameCount}',
      'total_p50_ms=${value.totalP50.toStringAsFixed(3)}',
      'total_p95_ms=${value.totalP95.toStringAsFixed(3)}',
      'total_p99_ms=${value.totalP99.toStringAsFixed(3)}',
      'total_max_ms=${value.totalMaximum.toStringAsFixed(3)}',
      'build_p95_ms=${value.buildP95.toStringAsFixed(3)}',
      'build_p99_ms=${value.buildP99.toStringAsFixed(3)}',
      'raster_p95_ms=${value.rasterP95.toStringAsFixed(3)}',
      'raster_p99_ms=${value.rasterP99.toStringAsFixed(3)}',
      'pipeline_p95_ms=${value.pipelineP95.toStringAsFixed(3)}',
      'pipeline_p99_ms=${value.pipelineP99.toStringAsFixed(3)}',
      'pipeline_frames_over_8_33_ms=${value.pipelineOver120Hz}',
      'pipeline_frames_over_16_67_ms=${value.pipelineOver60Hz}',
      if (refresh != null) ...[
        'refresh_period_ms=${refresh.refreshPeriodMs.toStringAsFixed(6)}',
        'pipeline_frames_over_refresh_budget=${refresh.pipelineFramesOverBudget}',
      ],
      'frame_interval_samples=${value.frameIntervalCount}',
      'frame_interval_p50_ms=${value.frameIntervalP50.toStringAsFixed(3)}',
      'frame_interval_p95_ms=${value.frameIntervalP95.toStringAsFixed(3)}',
      'frame_interval_p99_ms=${value.frameIntervalP99.toStringAsFixed(3)}',
      'frame_interval_max_ms=${value.frameIntervalMaximum.toStringAsFixed(3)}',
      'frame_intervals_over_8_33_ms=${value.frameIntervalsOver120Hz}',
      'frame_intervals_over_16_67_ms=${value.frameIntervalsOver60Hz}',
      if (refresh != null) ...[
        'frame_interval_max_periods=${refresh.frameIntervalMaximumPeriods.toStringAsFixed(3)}',
        'frame_intervals_over_1_5_periods=${refresh.frameIntervalsOverOneMissedRefresh}',
        'frame_intervals_over_2_5_periods=${refresh.frameIntervalsOverTwoMissedRefreshes}',
      ],
      'rss_mb=${value.rssMb.toStringAsFixed(1)}',
    ].join('\n');
  }

  String buildCsv() {
    final rows = <String>[
      'frame,vsync_start_us,raster_finish_wall_us,build_ms,raster_ms,total_ms,pipeline_ms',
    ];
    for (var index = 0; index < _samples.length; index++) {
      final sample = _samples[index];
      rows.add(
        '${index + 1},${sample.vsyncStartUs},${sample.rasterFinishWallUs},'
        '${sample.buildMs.toStringAsFixed(3)},'
        '${sample.rasterMs.toStringAsFixed(3)},'
        '${sample.totalMs.toStringAsFixed(3)},'
        '${sample.pipelineMs.toStringAsFixed(3)}',
      );
    }
    return rows.join('\n');
  }

  double _percentile(List<double> sorted, double percentile) {
    if (sorted.isEmpty) return 0;
    final index = ((sorted.length - 1) * percentile).round();
    return sorted[index];
  }

  void _notifyIfLive() {
    if (enableLiveUpdates) notifyListeners();
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _refreshTimer?.cancel();
    super.dispose();
  }
}
