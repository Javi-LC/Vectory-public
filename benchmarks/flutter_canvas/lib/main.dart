import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'atlas_quality_policy.dart';
import 'benchmark_scene.dart';
import 'frame_metrics.dart';

const _platformChannel = MethodChannel('vectory/benchmark_platform');

class _InteractionPhase {
  const _InteractionPhase(this.name, this.startMs, this.endMs);

  final String name;
  final int startMs;
  final int endMs;
}

const _interactionPhases = <_InteractionPhase>[
  _InteractionPhase('pan', 0, 4000),
  _InteractionPhase('zoom', 4000, 8000),
  _InteractionPhase('select_transform', 8000, 12000),
  _InteractionPhase('text_edit', 12000, 16000),
  _InteractionPhase('settle', 16000, 20000),
];

enum _TouchEventKind { start, update, end }

void main(List<String> arguments) {
  runApp(BenchmarkApp(config: BenchmarkRunConfig.fromArguments(arguments)));
}

class BenchmarkRunConfig {
  const BenchmarkRunConfig({
    this.autoRun = false,
    this.variant = BenchmarkVariant.full,
    this.outputPath,
    this.previewScale,
    this.atlasPixelRatioOverride,
  });

  factory BenchmarkRunConfig.fromArguments(List<String> arguments) {
    const definedAutoRun = bool.fromEnvironment('VECTORY_AUTORUN');
    const definedVariant = String.fromEnvironment(
      'VECTORY_VARIANT',
      defaultValue: 'full',
    );
    var autoRun = definedAutoRun;
    var variant = BenchmarkVariant.values.firstWhere(
      (candidate) => candidate.reportValue == definedVariant,
      orElse: () => BenchmarkVariant.full,
    );
    String? outputPath;
    double? previewScale;
    double? atlasPixelRatioOverride;

    for (final argument in arguments) {
      if (argument == '--autorun') {
        autoRun = true;
      } else if (argument.startsWith('--variant=')) {
        final requested = argument.substring('--variant='.length);
        variant = BenchmarkVariant.values.firstWhere(
          (candidate) => candidate.reportValue == requested,
          orElse: () => BenchmarkVariant.full,
        );
      } else if (argument.startsWith('--output=')) {
        outputPath = argument.substring('--output='.length);
      } else if (argument.startsWith('--preview-scale=')) {
        previewScale = _parseBoundedDouble(
          argument.substring('--preview-scale='.length),
          name: 'preview-scale',
          minimum: 0.25,
          maximum: 2.5,
        );
      } else if (argument.startsWith('--atlas-pixel-ratio=')) {
        atlasPixelRatioOverride = _parseAtlasPixelRatio(
          argument.substring('--atlas-pixel-ratio='.length),
        );
      }
    }

    return BenchmarkRunConfig(
      autoRun: autoRun,
      variant: variant,
      outputPath: outputPath,
      previewScale: previewScale,
      atlasPixelRatioOverride: atlasPixelRatioOverride,
    );
  }

  static double _parseBoundedDouble(
    String value, {
    required String name,
    required double minimum,
    required double maximum,
  }) {
    final parsed = double.tryParse(value);
    if (parsed == null || parsed < minimum || parsed > maximum) {
      throw FormatException(
        '$name must be between $minimum and $maximum: $value',
      );
    }
    return parsed;
  }

  static double _parseAtlasPixelRatio(String value) {
    final parsed = double.tryParse(value);
    if (parsed == null || !const <double>[1.5, 3, 6].contains(parsed)) {
      throw FormatException('atlas-pixel-ratio must be 1.5, 3, or 6: $value');
    }
    return parsed;
  }

  final bool autoRun;
  final BenchmarkVariant variant;
  final String? outputPath;
  final double? previewScale;
  final double? atlasPixelRatioOverride;

  bool get isQualityPreview =>
      variant.usesTextAtlas &&
      previewScale != null &&
      atlasPixelRatioOverride != null;
}

class BenchmarkApp extends StatelessWidget {
  const BenchmarkApp({super.key, this.config = const BenchmarkRunConfig()});

  final BenchmarkRunConfig config;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Vectory Flutter Benchmark',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6EE7F9),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF080B12),
        useMaterial3: true,
      ),
      home: BenchmarkScreen(config: config),
    );
  }
}

class BenchmarkScreen extends StatefulWidget {
  const BenchmarkScreen({super.key, required this.config});

  final BenchmarkRunConfig config;

  @override
  State<BenchmarkScreen> createState() => _BenchmarkScreenState();
}

class _BenchmarkScreenState extends State<BenchmarkScreen>
    with SingleTickerProviderStateMixin {
  static const _warmupDuration = Duration(seconds: 2);
  static const _measurementDuration = Duration(seconds: 20);

  late final BenchmarkSceneController _scene;
  late final FrameMetrics _metrics;
  late final AnimationController _automation;
  late final BenchmarkLabelAtlasCache _labelAtlasCache;
  late final BenchmarkLabelAtlasCache _highResolutionLabelAtlasCache;
  static const _atlasQualityPolicy = AtlasQualityPolicy();
  Timer? _measurementTimer;
  Timer? _activeAtlasRebuildTimer;
  Timer? _deferredAtlasRebuildTimer;
  Timer? _atlasQualityTimer;
  Timer? _atlasQualityTransitionTimer;
  final Stopwatch _measurementStopwatch = Stopwatch();
  double? _activeAtlasRebuildStartMs;
  double? _activeAtlasRebuildEndMs;
  int? _activeAtlasRebuildStartWallUs;
  int? _activeAtlasRebuildEndWallUs;
  Duration? _deferredAtlasRebuildDuration;
  Duration? _atlasQualityTransitionRebuildDuration;
  double? _atlasQualityTransitionStartMs;
  double? _atlasQualityTransitionEndMs;
  int? _atlasQualityTransitionStartWallUs;
  int? _atlasQualityTransitionEndWallUs;
  int? _atlasQualityLiveVisibleItems;
  bool _atlasQualityTransitionTriggered = false;
  int? _interactionMeasurementStartWallUs;
  int _lastScriptedEditStep = -1;
  final List<int> _touchInputWallTimesUs = [];
  int _touchStartEvents = 0;
  int _touchUpdateEvents = 0;
  int _touchEndEvents = 0;
  ui.Image? _rasterTile;
  Map<String, Object?> _nativeEnvironment = const {};
  bool _running = false;
  bool _measurementStarted = false;
  Offset _gestureWorldAnchor = Offset.zero;
  Offset _gestureNodeStart = Offset.zero;
  double _gestureScale = 1;
  bool _draggingNode = false;

  @override
  void initState() {
    super.initState();
    _scene = BenchmarkSceneController(BenchmarkFixture.standard());
    _scene.setVariant(widget.config.variant);
    _labelAtlasCache = BenchmarkLabelAtlasCache();
    _highResolutionLabelAtlasCache = BenchmarkLabelAtlasCache();
    _metrics = FrameMetrics(enableLiveUpdates: !widget.config.autoRun)..start();
    _automation =
        AnimationController(
            vsync: this,
            duration: _warmupDuration + _measurementDuration,
            animationBehavior: AnimationBehavior.preserve,
          )
          ..addListener(_driveAutomation)
          ..addStatusListener(_onAutomationStatus);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await _createRasterTile();
    if (!mounted) return;
    final previewScale = widget.config.previewScale;
    if (previewScale != null) {
      final view = View.of(context);
      _scene.setPreviewView(
        scale: previewScale,
        viewportSize: view.physicalSize / view.devicePixelRatio,
      );
    }
    if (widget.config.variant.usesTextAtlas) {
      await _ensureLabelAtlas();
    }
    if (!mounted) return;
    if (widget.config.variant.recordsTouchInput) {
      final view = View.of(context);
      _scene.setPreviewView(
        scale: 1,
        viewportSize: view.physicalSize / view.devicePixelRatio,
      );
    }
    try {
      final values = await _platformChannel.invokeMapMethod<String, Object?>(
        'getPlatformInfo',
      );
      if (values != null) _nativeEnvironment = values;
    } on MissingPluginException {
      // Widget tests and non-Windows hosts intentionally have no native peer.
    }

    if (!mounted || !widget.config.autoRun) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startBenchmark();
    });
  }

  Future<void> _createRasterTile() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = 72.0;
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, size, size),
      Paint()..color = const Color(0xFF172033),
    );
    for (var y = 0; y < 6; y++) {
      for (var x = 0; x < 6; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * 12, y * 12, 12, 12),
          Paint()
            ..color = (x + y).isEven
                ? const Color(0xFF37B8D4)
                : const Color(0xFF7057D9),
        );
      }
    }
    final image = await recorder.endRecording().toImage(72, 72);
    if (!mounted) {
      image.dispose();
      return;
    }
    setState(() => _rasterTile = image);
  }

  Future<void> _ensureLabelAtlas() async {
    if (_labelAtlasCache.atlas != null) return;
    final pixelRatio = _desiredAtlasPixelRatio();
    final atlas = await _labelAtlasCache.rebuild(
      _scene.fixture,
      pixelRatio: pixelRatio,
      pageLimitPx: _scene.variant.atlasPageLimitPx,
    );
    if (!mounted || atlas == null) return;
    if (!_scene.variant.rebuildsAtlasDuringMeasurement) {
      await _labelAtlasCache.rebuildPageForNode(_scene.fixture, 84);
    }
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _rebuildAtlasDuringMeasurement() async {
    if (!mounted || !_running || !_metrics.recording) return;
    _activeAtlasRebuildStartMs =
        _measurementStopwatch.elapsedMicroseconds / 1000;
    _activeAtlasRebuildStartWallUs = DateTime.now().microsecondsSinceEpoch;
    final duration = await _labelAtlasCache.rebuildPageForNode(
      _scene.fixture,
      84,
    );
    if (!mounted || duration == null) return;
    _activeAtlasRebuildEndWallUs = DateTime.now().microsecondsSinceEpoch;
    _activeAtlasRebuildEndMs = _measurementStopwatch.elapsedMicroseconds / 1000;
    setState(() {});
  }

  Future<void> _rebuildDirtyLabelAfterInteraction({
    bool waitForIdle = true,
  }) async {
    final nodeId = _scene.liveAtlasLabelId;
    if (!_scene.variant.paintsSelectedLabelLive || nodeId == null) return;
    if (waitForIdle) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted || _scene.liveAtlasLabelId != nodeId) return;
    final duration = await _labelAtlasCache.rebuildPageForNode(
      _scene.fixture,
      nodeId,
    );
    if (!mounted || duration == null || _scene.liveAtlasLabelId != nodeId) {
      return;
    }
    _deferredAtlasRebuildDuration = duration;
    _scene.setLiveAtlasLabel(null);
    setState(() {});
  }

  void _scheduleDirtyLabelRebuild() {
    _deferredAtlasRebuildTimer?.cancel();
    _deferredAtlasRebuildTimer = Timer(
      const Duration(milliseconds: 100),
      () => unawaited(_rebuildDirtyLabelAfterInteraction(waitForIdle: false)),
    );
  }

  AtlasQualitySelection _atlasQualitySelection() {
    return _atlasQualityPolicy.select(
      devicePixelRatio: View.of(context).devicePixelRatio,
      viewScale: _scene.scale,
      currentPixelRatio: _labelAtlasCache.atlas?.pixelRatio,
    );
  }

  double _desiredAtlasPixelRatio() {
    return widget.config.atlasPixelRatioOverride ??
        (_scene.variant.usesAdaptiveAtlasQuality
            ? _atlasQualitySelection().pixelRatio
            : 3.0);
  }

  Future<void> _updateAtlasQualityAfterInteraction({
    bool waitForIdle = true,
  }) async {
    if (!_scene.variant.usesAdaptiveAtlasQuality ||
        widget.config.atlasPixelRatioOverride != null ||
        _scene.variant.usesLiveTextQualityFallback) {
      return;
    }
    if (waitForIdle) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (!mounted || (_running && !_scene.variant.runsAtlasQualityTransition)) {
      return;
    }
    final selection = _atlasQualitySelection();
    final current = _labelAtlasCache.atlas;
    final visibleOverlay = _scene.variant.usesVisibleAtlasQualityOverlay;
    final currentQualityAtlas = visibleOverlay
        ? _highResolutionLabelAtlasCache.atlas
        : current;
    if (current == null ||
        currentQualityAtlas?.pixelRatio == selection.pixelRatio) {
      return;
    }
    final recordsTransition =
        _scene.variant.runsAtlasQualityTransition && _metrics.recording;
    if (recordsTransition) {
      _atlasQualityTransitionStartMs =
          _measurementStopwatch.elapsedMicroseconds / 1000;
      _atlasQualityTransitionStartWallUs =
          DateTime.now().microsecondsSinceEpoch;
    }
    final replacement = await (visibleOverlay
        ? _highResolutionLabelAtlasCache.rebuild(
            _scene.fixture,
            pixelRatio: selection.pixelRatio,
            pageLimitPx: 512,
            nodeIds: _scene.visibleNodeIds(
              View.of(context).physicalSize / View.of(context).devicePixelRatio,
            ),
            pageYield: const Duration(milliseconds: 17),
          )
        : _labelAtlasCache.rebuild(
            _scene.fixture,
            pixelRatio: selection.pixelRatio,
            pageLimitPx: _scene.variant.atlasPageLimitPx,
          ));
    if (!mounted || replacement == null) return;
    if (recordsTransition) {
      _atlasQualityTransitionEndWallUs = DateTime.now().microsecondsSinceEpoch;
      _atlasQualityTransitionEndMs =
          _measurementStopwatch.elapsedMicroseconds / 1000;
      _atlasQualityTransitionRebuildDuration = replacement.buildDuration;
    }
    setState(() {});
  }

  void _scheduleAtlasQualityUpdate() {
    if (!_scene.variant.usesAdaptiveAtlasQuality) return;
    _atlasQualityTimer?.cancel();
    _atlasQualityTimer = Timer(
      const Duration(milliseconds: 150),
      () => unawaited(_updateAtlasQualityAfterInteraction(waitForIdle: false)),
    );
  }

  void _driveAutomation() {
    final t = _automation.value;
    if (_scene.variant.recordsTouchInput) return;
    if (_scene.variant.runsEditorInteractionScript) {
      _driveEditorInteraction(t);
      return;
    }
    final phase = t * math.pi * 2;
    _scene.setAutomatedView(
      pan: Offset(
        -610 + math.sin(phase) * 440,
        -215 + math.sin(phase * 2) * 135,
      ),
      scale:
          _scene.variant.runsAtlasQualityTransition &&
              _atlasQualityTransitionTriggered
          ? 1.0
          : 0.64 + math.sin(phase * 1.5) * 0.10,
      selectedId: 84,
      selectedDelta: Offset(math.sin(phase * 4) * 52, math.cos(phase * 3) * 34),
    );
  }

  void _driveEditorInteraction(double animationValue) {
    final measurementSeconds =
        animationValue *
            (_warmupDuration + _measurementDuration).inMilliseconds /
            1000 -
        _warmupDuration.inMilliseconds / 1000;
    if (measurementSeconds < 0) {
      _scene.setAutomatedView(
        pan: const Offset(-880, -215),
        scale: 0.64,
        selectedId: null,
        selectedDelta: Offset.zero,
      );
      return;
    }

    if (measurementSeconds < 4) {
      final progress = measurementSeconds / 4;
      _scene.setAutomatedView(
        pan: Offset(
          -880 + progress * 400,
          -215 + math.sin(progress * math.pi) * 70,
        ),
        scale: 0.64,
        selectedId: null,
        selectedDelta: Offset.zero,
      );
      return;
    }

    if (measurementSeconds < 8) {
      final progress = (measurementSeconds - 4) / 4;
      final eased = Curves.easeInOut.transform(progress.clamp(0, 1));
      _scene.setAutomatedView(
        pan: Offset(-480 - eased * 130, -215 - eased * 35),
        scale: 0.64 + eased * 0.36,
        selectedId: null,
        selectedDelta: Offset.zero,
      );
      return;
    }

    if (measurementSeconds < 12) {
      final progress = (measurementSeconds - 8) / 4;
      _scene.setAutomatedView(
        pan: const Offset(-610, -250),
        scale: 1,
        selectedId: 84,
        selectedDelta: Offset(
          Curves.easeInOut.transform(progress.clamp(0, 1)) * 72,
          math.sin(progress * math.pi) * 28,
        ),
      );
      return;
    }

    const editedText = 'Diseño móvil';
    if (measurementSeconds < 16) {
      final editStep = ((measurementSeconds - 12) / 0.3).floor().clamp(
        0,
        editedText.length,
      );
      if (editStep != _lastScriptedEditStep) {
        _lastScriptedEditStep = editStep;
        _scene.editLabel(
          84,
          'Objeto 85 · ${editedText.substring(0, editStep)}',
        );
      }
    }
    _scene.setAutomatedView(
      pan: const Offset(-610, -250),
      scale: 1,
      selectedId: 84,
      selectedDelta: const Offset(72, 0),
    );
  }

  void _triggerAtlasQualityTransition() {
    if (!mounted || !_running || !_metrics.recording) return;
    _atlasQualityTransitionTriggered = true;
    _driveAutomation();
    if (_scene.variant.usesLiveTextQualityFallback) {
      _atlasQualityTransitionStartMs =
          _measurementStopwatch.elapsedMicroseconds / 1000;
      _atlasQualityTransitionStartWallUs =
          DateTime.now().microsecondsSinceEpoch;
      _atlasQualityLiveVisibleItems = _scene
          .visibleNodeIds(
            View.of(context).physicalSize / View.of(context).devicePixelRatio,
          )
          .length;
      _scene.setPaintAllAtlasLabelsLive(true);
      _atlasQualityTransitionEndWallUs = DateTime.now().microsecondsSinceEpoch;
      _atlasQualityTransitionEndMs =
          _measurementStopwatch.elapsedMicroseconds / 1000;
      return;
    }
    _scheduleAtlasQualityUpdate();
  }

  void _onAutomationStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _measurementTimer?.cancel();
    _activeAtlasRebuildTimer?.cancel();
    _atlasQualityTransitionTimer?.cancel();
    _measurementStopwatch.stop();
    if (_metrics.recording) _metrics.endMeasurement();
    setState(() => _running = false);
    if (widget.config.autoRun) unawaited(_finishAutomatedRun());
  }

  Map<String, Object?> _environment() {
    final view = View.of(context);
    final atlas = _labelAtlasCache.atlas;
    final highResolutionAtlas = _highResolutionLabelAtlasCache.atlas;
    final rebuildStartWallUs = _activeAtlasRebuildStartWallUs;
    final rebuildEndWallUs = _activeAtlasRebuildEndWallUs;
    final rebuildWindow = rebuildStartWallUs != null && rebuildEndWallUs != null
        ? _metrics.snapshotForWallWindow(
            startWallTimeUs: rebuildStartWallUs - 100000,
            endWallTimeUs: rebuildEndWallUs + 250000,
          )
        : null;
    final qualityStartWallUs = _atlasQualityTransitionStartWallUs;
    final qualityEndWallUs = _atlasQualityTransitionEndWallUs;
    final qualityTransitionWindow =
        qualityStartWallUs != null && qualityEndWallUs != null
        ? _metrics.snapshotForWallWindow(
            startWallTimeUs: qualityStartWallUs - 100000,
            endWallTimeUs: qualityEndWallUs + 250000,
          )
        : null;
    final qualitySelection =
        atlas != null && _scene.variant.usesAdaptiveAtlasQuality
        ? _atlasQualitySelection()
        : null;
    return <String, Object?>{
      'surface_width_px': view.physicalSize.width.round(),
      'surface_height_px': view.physicalSize.height.round(),
      'device_pixel_ratio': view.devicePixelRatio.toStringAsFixed(3),
      'display_refresh_hz': view.display.refreshRate.toStringAsFixed(3),
      ..._nativeEnvironment,
      ..._interactionEnvironment(),
      ..._touchInputEnvironment(),
      if (atlas != null) ...{
        'atlas_cache_revision': _labelAtlasCache.revision,
        'atlas_pixel_ratio': atlas.pixelRatio.toStringAsFixed(1),
        'atlas_page_limit_px': atlas.pageLimitPx,
        'atlas_pages': atlas.pages.length,
        'atlas_max_page_width_px': atlas.maximumPageWidthPx,
        'atlas_max_page_height_px': atlas.maximumPageHeightPx,
        'atlas_texture_pixels': atlas.texturePixels,
        'atlas_texture_estimated_mb':
            (atlas.estimatedTextureBytes / (1024 * 1024)).toStringAsFixed(3),
        'atlas_build_ms': (atlas.buildDuration.inMicroseconds / 1000)
            .toStringAsFixed(3),
        'atlas_items_per_page': atlas.itemsPerPage,
        if (_labelAtlasCache.lastPageBuildDuration != null)
          'atlas_page_rebuild_ms':
              (_labelAtlasCache.lastPageBuildDuration!.inMicroseconds / 1000)
                  .toStringAsFixed(3),
        'atlas_rebuild_during_measurement':
            _scene.variant.rebuildsAtlasDuringMeasurement,
        'atlas_selected_label_live': _scene.variant.paintsSelectedLabelLive,
        if (_scene.variant.paintsSelectedLabelLive)
          'atlas_live_label_id': _scene.selectedId,
        if (_deferredAtlasRebuildDuration != null)
          'atlas_deferred_page_rebuild_ms':
              (_deferredAtlasRebuildDuration!.inMicroseconds / 1000)
                  .toStringAsFixed(3),
        if (qualitySelection != null) ...{
          'atlas_quality_recommended_pixel_ratio': qualitySelection.pixelRatio
              .toStringAsFixed(1),
          'atlas_quality_screen_pixels_per_logical_pixel': qualitySelection
              .screenPixelsPerLogicalPixel
              .toStringAsFixed(3),
          'atlas_quality_resolution_limited':
              qualitySelection.isResolutionLimited,
        },
        if (_scene.variant.runsAtlasQualityTransition) ...{
          'atlas_quality_transition_target_scale': '1.000',
          if (_atlasQualityTransitionRebuildDuration != null)
            'atlas_quality_transition_rebuild_ms':
                (_atlasQualityTransitionRebuildDuration!.inMicroseconds / 1000)
                    .toStringAsFixed(3),
          if (_atlasQualityTransitionStartMs != null)
            'atlas_quality_transition_start_offset_ms':
                _atlasQualityTransitionStartMs!.toStringAsFixed(3),
          if (_atlasQualityTransitionEndMs != null)
            'atlas_quality_transition_end_offset_ms':
                _atlasQualityTransitionEndMs!.toStringAsFixed(3),
          if (qualityTransitionWindow != null) ...{
            'atlas_quality_transition_window_frames':
                qualityTransitionWindow.frameCount,
            'atlas_quality_transition_window_pipeline_max_ms':
                qualityTransitionWindow.pipelineMaximum.toStringAsFixed(3),
            'atlas_quality_transition_window_total_max_ms':
                qualityTransitionWindow.totalMaximum.toStringAsFixed(3),
            'atlas_quality_transition_window_frame_interval_max_ms':
                qualityTransitionWindow.frameIntervalMaximum.toStringAsFixed(3),
          },
        },
        if (_scene.variant.usesLiveTextQualityFallback) ...{
          'atlas_quality_live_text_fallback': true,
          if (_atlasQualityLiveVisibleItems != null)
            'atlas_quality_live_visible_items': _atlasQualityLiveVisibleItems,
        },
        if (highResolutionAtlas != null) ...{
          'atlas_quality_overlay_pixel_ratio': highResolutionAtlas.pixelRatio
              .toStringAsFixed(1),
          'atlas_quality_overlay_items': highResolutionAtlas.entries.length,
          'atlas_quality_overlay_page_limit_px':
              highResolutionAtlas.pageLimitPx,
          'atlas_quality_overlay_pages': highResolutionAtlas.pages.length,
          'atlas_quality_overlay_texture_estimated_mb':
              (highResolutionAtlas.estimatedTextureBytes / (1024 * 1024))
                  .toStringAsFixed(3),
          'atlas_quality_combined_texture_estimated_mb':
              ((atlas.estimatedTextureBytes +
                          highResolutionAtlas.estimatedTextureBytes) /
                      (1024 * 1024))
                  .toStringAsFixed(3),
        },
        if (_activeAtlasRebuildStartMs != null)
          'atlas_rebuild_start_offset_ms': _activeAtlasRebuildStartMs!
              .toStringAsFixed(3),
        if (_activeAtlasRebuildEndMs != null)
          'atlas_rebuild_end_offset_ms': _activeAtlasRebuildEndMs!
              .toStringAsFixed(3),
        if (rebuildWindow != null) ...{
          'atlas_rebuild_window_frames': rebuildWindow.frameCount,
          'atlas_rebuild_window_pipeline_max_ms': rebuildWindow.pipelineMaximum
              .toStringAsFixed(3),
          'atlas_rebuild_window_total_max_ms': rebuildWindow.totalMaximum
              .toStringAsFixed(3),
          'atlas_rebuild_window_frame_interval_max_ms': rebuildWindow
              .frameIntervalMaximum
              .toStringAsFixed(3),
        },
      },
    };
  }

  Map<String, Object?> _interactionEnvironment() {
    final measurementStart = _interactionMeasurementStartWallUs;
    if (!_scene.variant.runsEditorInteractionScript ||
        measurementStart == null) {
      return const {};
    }
    final refreshPeriodMs = 1000 / View.of(context).display.refreshRate;
    final values = <String, Object?>{'interaction_script_version': 1};
    for (final phase in _interactionPhases) {
      final snapshot = _metrics.snapshotForWallWindow(
        startWallTimeUs: measurementStart + phase.startMs * 1000,
        endWallTimeUs: measurementStart + phase.endMs * 1000,
      );
      final prefix = 'interaction_phase_${phase.name}';
      values
        ..['${prefix}_frames'] = snapshot.frameCount
        ..['${prefix}_build_p95_ms'] = snapshot.buildP95.toStringAsFixed(3)
        ..['${prefix}_raster_p95_ms'] = snapshot.rasterP95.toStringAsFixed(3)
        ..['${prefix}_pipeline_p95_ms'] = snapshot.pipelineP95.toStringAsFixed(
          3,
        )
        ..['${prefix}_pipeline_p99_ms'] = snapshot.pipelineP99.toStringAsFixed(
          3,
        )
        ..['${prefix}_pipeline_max_ms'] = snapshot.pipelineMaximum
            .toStringAsFixed(3)
        ..['${prefix}_frame_interval_max_ms'] = snapshot.frameIntervalMaximum
            .toStringAsFixed(3)
        ..['${prefix}_frame_interval_max_periods'] =
            (snapshot.frameIntervalMaximum / refreshPeriodMs).toStringAsFixed(
              3,
            );
    }
    return values;
  }

  Map<String, Object?> _touchInputEnvironment() {
    if (!_scene.variant.recordsTouchInput) return const {};
    final latency = _metrics.inputLatencyMetrics(_touchInputWallTimesUs);
    return <String, Object?>{
      'touch_input_source': 'android_or_physical_pointer_events',
      'touch_scale_start_events': _touchStartEvents,
      'touch_scale_update_events': _touchUpdateEvents,
      'touch_scale_end_events': _touchEndEvents,
      'touch_input_events': latency.eventCount,
      'touch_input_latency_samples': latency.sampleCount,
      'touch_input_latency_unmatched': latency.unmatchedEventCount,
      'touch_input_to_next_raster_p50_ms': latency.p50Ms.toStringAsFixed(3),
      'touch_input_to_next_raster_p95_ms': latency.p95Ms.toStringAsFixed(3),
      'touch_input_to_next_raster_p99_ms': latency.p99Ms.toStringAsFixed(3),
      'touch_input_to_next_raster_max_ms': latency.maximumMs.toStringAsFixed(3),
      'touch_final_scale': _scene.scale.toStringAsFixed(3),
      'touch_final_pan_x': _scene.pan.dx.toStringAsFixed(3),
      'touch_final_pan_y': _scene.pan.dy.toStringAsFixed(3),
      'touch_final_selected_id': _scene.selectedId ?? -1,
      'touch_final_selected_delta_x': _scene.selectedDelta.dx.toStringAsFixed(
        3,
      ),
      'touch_final_selected_delta_y': _scene.selectedDelta.dy.toStringAsFixed(
        3,
      ),
    };
  }

  String _buildReport() {
    return _metrics.buildReport(
      fixtureCount: 200,
      variant: _scene.variant.reportValue,
      environment: _environment(),
    );
  }

  Future<void> _finishAutomatedRun() async {
    if (_scene.variant.paintsSelectedLabelLive) {
      await _rebuildDirtyLabelAfterInteraction();
    }
    if (_scene.variant.usesAdaptiveAtlasQuality) {
      await _updateAtlasQualityAfterInteraction();
    }
    // FrameTiming callbacks are delivered in batches. Keep the already-closed
    // timestamp window alive briefly so its final batch reaches the collector.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final report = _buildReport();
    try {
      final outputPath = widget.config.outputPath;
      if (outputPath != null && outputPath.isNotEmpty) {
        await File(outputPath).writeAsString('$report\n', flush: true);
      } else {
        stdout.writeln(report);
        if (Platform.isAndroid) {
          await _platformChannel.invokeMethod<void>('report', report);
        }
      }
    } on Object catch (error) {
      stderr.writeln('benchmark_output_error=$error');
      exit(1);
    }
    unawaited(_platformChannel.invokeMethod<void>('quit'));
  }

  void _startBenchmark() {
    _metrics
      ..recording = false
      ..reset();
    _activeAtlasRebuildTimer?.cancel();
    _atlasQualityTransitionTimer?.cancel();
    _measurementStopwatch
      ..stop()
      ..reset();
    _activeAtlasRebuildStartMs = null;
    _activeAtlasRebuildEndMs = null;
    _activeAtlasRebuildStartWallUs = null;
    _activeAtlasRebuildEndWallUs = null;
    _deferredAtlasRebuildDuration = null;
    _atlasQualityTransitionRebuildDuration = null;
    _atlasQualityTransitionStartMs = null;
    _atlasQualityTransitionEndMs = null;
    _atlasQualityTransitionStartWallUs = null;
    _atlasQualityTransitionEndWallUs = null;
    _atlasQualityLiveVisibleItems = null;
    _atlasQualityTransitionTriggered = false;
    _interactionMeasurementStartWallUs = null;
    _lastScriptedEditStep = -1;
    _touchInputWallTimesUs.clear();
    _touchStartEvents = 0;
    _touchUpdateEvents = 0;
    _touchEndEvents = 0;
    if (_scene.variant.runsEditorInteractionScript) {
      _scene.editLabel(84, 'Objeto 85');
    }
    _scene.setPaintAllAtlasLabelsLive(_scene.variant.recordsTouchInput);
    _highResolutionLabelAtlasCache.invalidate();
    _deferredAtlasRebuildTimer?.cancel();
    _atlasQualityTimer?.cancel();
    if (_scene.variant.paintsSelectedLabelLive ||
        _scene.variant.usesAdaptiveAtlasQuality) {
      _labelAtlasCache.cancelPendingRebuild();
      _highResolutionLabelAtlasCache.cancelPendingRebuild();
    }
    _measurementStarted = false;
    if (_scene.variant.paintsSelectedLabelLive) {
      _scene.setLiveAtlasLabel(84);
    } else {
      _scene.setLiveAtlasLabel(null);
    }
    setState(() => _running = true);
    _measurementTimer?.cancel();
    _measurementTimer = Timer(_warmupDuration, () {
      if (!mounted || !_running || _measurementStarted) return;
      _measurementStarted = true;
      _metrics.beginMeasurement();
      _interactionMeasurementStartWallUs =
          DateTime.now().microsecondsSinceEpoch;
      _measurementStopwatch.start();
      if (_scene.variant.rebuildsAtlasDuringMeasurement) {
        _activeAtlasRebuildTimer = Timer(
          const Duration(seconds: 5),
          () => unawaited(_rebuildAtlasDuringMeasurement()),
        );
      }
      if (_scene.variant.runsAtlasQualityTransition) {
        _atlasQualityTransitionTimer = Timer(
          _scene.variant.runsEditorInteractionScript
              ? const Duration(seconds: 8)
              : const Duration(seconds: 5),
          _triggerAtlasQualityTransition,
        );
      }
    });
    _automation.forward(from: 0);
  }

  void _stopBenchmark() {
    _measurementTimer?.cancel();
    _activeAtlasRebuildTimer?.cancel();
    _atlasQualityTransitionTimer?.cancel();
    _measurementStopwatch.stop();
    _automation.stop();
    if (_metrics.recording) {
      _metrics.endMeasurement();
    } else {
      _metrics.recording = false;
    }
    setState(() => _running = false);
  }

  void _onScaleStart(ScaleStartDetails details) {
    _recordTouchInput(_TouchEventKind.start);
    _deferredAtlasRebuildTimer?.cancel();
    _atlasQualityTimer?.cancel();
    if (_scene.variant.usesTextAtlas) {
      _labelAtlasCache.cancelPendingRebuild();
    }
    if (!_scene.variant.recordsTouchInput) {
      _automation.stop();
      if (_running) _stopBenchmark();
    }
    _gestureScale = _scene.scale;
    _gestureWorldAnchor = _scene.screenToWorld(details.localFocalPoint);
    final hit = _scene.hitTest(_gestureWorldAnchor);
    _draggingNode = details.pointerCount == 1 && hit != null;
    if (_draggingNode) {
      _scene.select(hit!);
      if (_scene.variant.paintsSelectedLabelLive) {
        _scene.setLiveAtlasLabel(hit);
      }
      _gestureNodeStart = _scene.selectedDelta;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    _recordTouchInput(_TouchEventKind.update);
    if (_draggingNode && details.pointerCount == 1) {
      final worldNow = _scene.screenToWorld(details.localFocalPoint);
      _scene.moveSelected(_gestureNodeStart + worldNow - _gestureWorldAnchor);
      return;
    }
    final nextScale = (_gestureScale * details.scale).clamp(0.25, 2.5);
    _scene.setViewAround(
      screenPoint: details.localFocalPoint,
      worldAnchor: _gestureWorldAnchor,
      scale: nextScale,
    );
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _recordTouchInput(_TouchEventKind.end);
    if (_scene.variant.paintsSelectedLabelLive &&
        _scene.liveAtlasLabelId != null) {
      _scheduleDirtyLabelRebuild();
    }
    _scheduleAtlasQualityUpdate();
  }

  void _recordTouchInput(_TouchEventKind kind) {
    if (!_scene.variant.recordsTouchInput || !_metrics.recording) return;
    _touchInputWallTimesUs.add(DateTime.now().microsecondsSinceEpoch);
    switch (kind) {
      case _TouchEventKind.start:
        _touchStartEvents++;
        break;
      case _TouchEventKind.update:
        _touchUpdateEvents++;
        break;
      case _TouchEventKind.end:
        _touchEndEvents++;
        break;
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final worldAnchor = _scene.screenToWorld(event.localPosition);
    final factor = math.exp(-event.scrollDelta.dy * 0.0012);
    _scene.setViewAround(
      screenPoint: event.localPosition,
      worldAnchor: worldAnchor,
      scale: (_scene.scale * factor).clamp(0.25, 2.5),
    );
    _scheduleAtlasQualityUpdate();
  }

  Future<void> _copyResults() async {
    await Clipboard.setData(
      ClipboardData(
        text: _metrics.buildReport(
          fixtureCount: 200,
          variant: _scene.variant.reportValue,
          environment: _environment(),
        ),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Resultado copiado al portapapeles')),
    );
  }

  Future<void> _copyCsv() async {
    await Clipboard.setData(ClipboardData(text: _metrics.buildCsv()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('CSV crudo copiado al portapapeles')),
    );
  }

  void _changeVariant(BenchmarkVariant? variant) {
    if (variant == null || variant == _scene.variant) return;
    if (_running) _stopBenchmark();
    _deferredAtlasRebuildTimer?.cancel();
    _atlasQualityTimer?.cancel();
    _scene.setLiveAtlasLabel(null);
    _scene.setPaintAllAtlasLabelsLive(false);
    _scene.setVariant(variant);
    _highResolutionLabelAtlasCache.invalidate();
    if (variant.usesTextAtlas) {
      final currentAtlas = _labelAtlasCache.atlas;
      final desiredPixelRatio = _desiredAtlasPixelRatio();
      if (currentAtlas?.pageLimitPx != variant.atlasPageLimitPx ||
          currentAtlas?.pixelRatio != desiredPixelRatio) {
        _labelAtlasCache.invalidate();
      }
      unawaited(_ensureLabelAtlas());
    }
    _metrics.reset();
    setState(() {});
  }

  @override
  void dispose() {
    _measurementTimer?.cancel();
    _activeAtlasRebuildTimer?.cancel();
    _atlasQualityTransitionTimer?.cancel();
    _deferredAtlasRebuildTimer?.cancel();
    _atlasQualityTimer?.cancel();
    _automation.dispose();
    _metrics.dispose();
    _scene.dispose();
    _rasterTile?.dispose();
    _labelAtlasCache.dispose();
    _highResolutionLabelAtlasCache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerSignal: _onPointerSignal,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: _onScaleStart,
                onScaleUpdate: _onScaleUpdate,
                onScaleEnd: _onScaleEnd,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: BenchmarkScenePainter(
                      controller: _scene,
                      rasterTile: _rasterTile,
                      labelAtlas: _labelAtlasCache.atlas,
                      highResolutionLabelAtlas:
                          _highResolutionLabelAtlasCache.atlas,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          if (widget.config.isQualityPreview)
            Positioned(
              left: 20,
              top: 20,
              child: _QualityPreviewBadge(
                scale: widget.config.previewScale!,
                atlasPixelRatio: widget.config.atlasPixelRatioOverride!,
              ),
            )
          else ...[
            Positioned(
              left: 20,
              top: 20,
              child: _BenchmarkHeader(
                running: _running,
                onRun: _running ? _stopBenchmark : _startBenchmark,
                onReset: _metrics.reset,
                onCopy: _copyResults,
                onCopyCsv: _copyCsv,
                variant: _scene.variant,
                onVariantChanged: _changeVariant,
              ),
            ),
            Positioned(
              right: 20,
              top: 20,
              child: AnimatedBuilder(
                animation: _metrics,
                builder: (context, _) => MetricsPanel(
                  snapshot: _metrics.snapshot,
                  recording: _metrics.recording,
                ),
              ),
            ),
            const Positioned(
              left: 20,
              bottom: 16,
              child: Text(
                'Arrastra un objeto para transformarlo · Arrastra el fondo para mover · Rueda para zoom',
                style: TextStyle(color: Color(0xFF9AA6BD), fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QualityPreviewBadge extends StatelessWidget {
  const _QualityPreviewBadge({
    required this.scale,
    required this.atlasPixelRatio,
  });

  final double scale;
  final double atlasPixelRatio;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xE6121722),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(
          'CALIDAD DE ATLAS · ${atlasPixelRatio.toStringAsFixed(1)}x · '
          'ZOOM ${scale.toStringAsFixed(2)}x',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

class _BenchmarkHeader extends StatelessWidget {
  const _BenchmarkHeader({
    required this.running,
    required this.onRun,
    required this.onReset,
    required this.onCopy,
    required this.onCopyCsv,
    required this.variant,
    required this.onVariantChanged,
  });

  final bool running;
  final VoidCallback onRun;
  final VoidCallback onReset;
  final VoidCallback onCopy;
  final VoidCallback onCopyCsv;
  final BenchmarkVariant variant;
  final ValueChanged<BenchmarkVariant?> onVariantChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xE6121722),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VECTORY · FLUTTER CANVAS BENCHMARK',
              style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2),
            ),
            const SizedBox(height: 4),
            const Text(
              'Fixture S2 · 200 objetos · prototipo, no arquitectura de producción',
              style: TextStyle(color: Color(0xFF9AA6BD), fontSize: 12),
            ),
            const SizedBox(height: 12),
            DropdownButton<BenchmarkVariant>(
              value: variant,
              onChanged: running ? null : onVariantChanged,
              items: [
                for (final option in BenchmarkVariant.values)
                  DropdownMenuItem(value: option, child: Text(option.label)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onRun,
                  icon: Icon(running ? Icons.stop : Icons.play_arrow),
                  label: Text(running ? 'Detener' : 'Ejecutar 20 s'),
                ),
                OutlinedButton(
                  onPressed: onReset,
                  child: const Text('Reiniciar'),
                ),
                OutlinedButton(
                  onPressed: onCopy,
                  child: const Text('Copiar resumen'),
                ),
                OutlinedButton(
                  onPressed: onCopyCsv,
                  child: const Text('Copiar CSV'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class MetricsPanel extends StatelessWidget {
  const MetricsPanel({
    super.key,
    required this.snapshot,
    required this.recording,
  });

  final FrameMetricsSnapshot snapshot;
  final bool recording;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xE6121722),
      child: SizedBox(
        width: 270,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: recording
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(recording ? 'MIDIENDO' : 'EN ESPERA'),
                ],
              ),
              const Divider(height: 24),
              _metric('Frames', '${snapshot.frameCount}'),
              _metric(
                'Total p50',
                '${snapshot.totalP50.toStringAsFixed(2)} ms',
              ),
              _metric(
                'Total p95',
                '${snapshot.totalP95.toStringAsFixed(2)} ms',
              ),
              _metric(
                'Build p95',
                '${snapshot.buildP95.toStringAsFixed(2)} ms',
              ),
              _metric(
                'Raster p95',
                '${snapshot.rasterP95.toStringAsFixed(2)} ms',
              ),
              _metric(
                'Pipeline p99',
                '${snapshot.pipelineP99.toStringAsFixed(2)} ms',
              ),
              _metric(
                'Interval p95',
                '${snapshot.frameIntervalP95.toStringAsFixed(2)} ms',
              ),
              _metric('Interval > 8,33', '${snapshot.frameIntervalsOver120Hz}'),
              _metric('Interval > 16,67', '${snapshot.frameIntervalsOver60Hz}'),
              _metric('Memoria RSS', '${snapshot.rssMb.toStringAsFixed(1)} MB'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF9AA6BD)),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
