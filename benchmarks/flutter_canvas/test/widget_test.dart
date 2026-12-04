import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory_flutter_benchmark/benchmark_scene.dart';
import 'package:vectory_flutter_benchmark/frame_metrics.dart';
import 'package:vectory_flutter_benchmark/main.dart';

void main() {
  test('standard fixture is deterministic and contains 200 objects', () {
    final first = BenchmarkFixture.standard();
    final second = BenchmarkFixture.standard();

    expect(first.nodes, hasLength(200));
    expect(second.nodes, hasLength(200));
    expect(first.nodes[84].bounds, second.nodes[84].bounds);
    expect(first.nodes[84].color, second.nodes[84].color);

    first.dispose();
    second.dispose();
  });

  test('fixture label edits replace the cached painter deterministically', () {
    final fixture = BenchmarkFixture.standard();
    final original = fixture.cachedLabels[84]!;

    fixture.updateLabel(84, 'Objeto 85 · Diseño móvil');

    expect(fixture.cachedLabels[84], isNot(same(original)));
    expect(fixture.cachedLabels[84]!.plainText, 'Objeto 85 · Diseño móvil');
    fixture.dispose();
  });

  test('refresh metrics classify missed periods relative to actual Hz', () {
    final metrics = RefreshRateMetrics.fromValues(
      refreshHz: 120,
      pipelineMs: const [8, 8.34, 9],
      frameIntervalsMs: const [8.3, 16.6, 24.9],
    );

    expect(metrics.refreshPeriodMs, closeTo(8.333333, 0.000001));
    expect(metrics.pipelineFramesOverBudget, 2);
    expect(metrics.frameIntervalsOverOneMissedRefresh, 2);
    expect(metrics.frameIntervalsOverTwoMissedRefreshes, 1);
    expect(metrics.frameIntervalMaximumPeriods, closeTo(2.988, 0.001));
  });

  test('refresh metrics reject invalid display frequencies', () {
    expect(
      () => RefreshRateMetrics.fromValues(
        refreshHz: 0,
        pipelineMs: const [],
        frameIntervalsMs: const [],
      ),
      throwsArgumentError,
    );
  });

  test('input latency maps events to the next raster completion', () {
    final metrics = InputLatencyMetrics.fromWallTimes(
      inputWallTimesUs: const [1000, 2500, 7000],
      rasterFinishWallTimesUs: const [2000, 5000],
    );

    expect(metrics.eventCount, 3);
    expect(metrics.sampleCount, 2);
    expect(metrics.unmatchedEventCount, 1);
    expect(metrics.p50Ms, 2.5);
    expect(metrics.p95Ms, 2.5);
    expect(metrics.maximumMs, 2.5);
  });

  test('diagnostic variants isolate text and raster content', () {
    expect(BenchmarkVariant.cachedTextOnlyNoEffects.usesText, isTrue);
    expect(BenchmarkVariant.cachedTextOnlyNoEffects.usesRaster, isFalse);
    expect(BenchmarkVariant.rasterOnlyNoEffects.usesText, isFalse);
    expect(BenchmarkVariant.rasterOnlyNoEffects.usesRaster, isTrue);
    expect(BenchmarkVariant.cachedTextNoEffects.usesText, isTrue);
    expect(BenchmarkVariant.cachedTextNoEffects.usesRaster, isTrue);
    expect(BenchmarkVariant.cachedTextAtlasNoEffects.usesTextAtlas, isTrue);
    expect(BenchmarkVariant.cachedTextAtlasNoEffects.usesRaster, isTrue);
    expect(BenchmarkVariant.cachedTextAtlasNoEffects.atlasPageLimitPx, 1024);
    expect(
      BenchmarkVariant
          .cachedTextAtlasActiveRebuildNoEffects
          .rebuildsAtlasDuringMeasurement,
      isTrue,
    );
    expect(
      BenchmarkVariant.cachedTextAtlasActiveRebuildNoEffects.atlasPageLimitPx,
      1024,
    );
    expect(
      BenchmarkVariant
          .cachedTextAtlasDirtyLabelNoEffects
          .paintsSelectedLabelLive,
      isTrue,
    );
    expect(
      BenchmarkVariant.cachedTextAtlasDirtyLabelNoEffects.atlasPageLimitPx,
      1024,
    );
    expect(
      BenchmarkVariant
          .cachedTextAtlasAdaptiveNoEffects
          .usesAdaptiveAtlasQuality,
      isTrue,
    );
    expect(
      BenchmarkVariant
          .cachedTextAtlasAdaptiveTransitionNoEffects
          .runsAtlasQualityTransition,
      isTrue,
    );
    expect(
      BenchmarkVariant
          .cachedTextAtlasAdaptiveVisibleTransitionNoEffects
          .usesVisibleAtlasQualityOverlay,
      isTrue,
    );
    expect(
      BenchmarkVariant
          .cachedTextAtlasAdaptiveLiveTransitionNoEffects
          .usesLiveTextQualityFallback,
      isTrue,
    );
    expect(
      BenchmarkVariant
          .cachedTextAtlasAdaptiveLiveTransitionEffects
          .usesLiveTextQualityFallback,
      isTrue,
    );
    expect(
      BenchmarkVariant.cachedTextAtlasAdaptiveLiveTransitionEffects.usesEffects,
      isTrue,
    );
    expect(BenchmarkVariant.editorInteractionEffects.usesEffects, isTrue);
    expect(
      BenchmarkVariant.editorInteractionEffects.usesLiveTextQualityFallback,
      isTrue,
    );
    expect(
      BenchmarkVariant.editorInteractionEffects.runsEditorInteractionScript,
      isTrue,
    );
    expect(BenchmarkVariant.touchInputEffects.recordsTouchInput, isTrue);
    expect(BenchmarkVariant.touchInputEffects.usesEffects, isTrue);
    expect(
      BenchmarkVariant.touchInputEffects.runsAtlasQualityTransition,
      isFalse,
    );
    expect(
      BenchmarkVariant.touchInputEffects.usesLiveTextQualityFallback,
      isTrue,
    );
    expect(BenchmarkVariant.cachedTextAtlas512NoEffects.usesTextAtlas, isTrue);
    expect(BenchmarkVariant.cachedTextAtlas512NoEffects.atlasPageLimitPx, 512);
    expect(BenchmarkVariant.cachedTextAtlas768NoEffects.usesTextAtlas, isTrue);
    expect(BenchmarkVariant.cachedTextAtlas768NoEffects.atlasPageLimitPx, 768);
  });

  testWidgets('text atlas is paged, bounded, and invalidatable', (
    tester,
  ) async {
    final fixture = BenchmarkFixture.standard();
    final cache = BenchmarkLabelAtlasCache();
    final atlas = await cache.rebuild(fixture);

    expect(atlas, isNotNull);
    expect(atlas!.entries, hasLength(fixture.nodes.length));
    expect(atlas.pages.length, greaterThan(1));
    expect(atlas.maximumPageWidthPx, lessThanOrEqualTo(atlas.pageLimitPx));
    expect(atlas.maximumPageHeightPx, lessThanOrEqualTo(atlas.pageLimitPx));
    expect(atlas.estimatedTextureBytes, greaterThan(0));
    final threeXTextureBytes = atlas.estimatedTextureBytes;
    expect(cache.revision, 1);

    final pageIndex = atlas.entries[84]!.pageIndex;
    final previousPage = atlas.pages[pageIndex];
    final canceledBuild = cache.rebuildPageForNode(fixture, 84);
    cache.cancelPendingRebuild();
    expect(await canceledBuild, isNull);
    expect(atlas.pages[pageIndex], same(previousPage));
    expect(cache.revision, 3);

    final pageBuildDuration = await cache.rebuildPageForNode(fixture, 84);
    expect(pageBuildDuration, isNotNull);
    expect(atlas.pages[pageIndex], isNot(same(previousPage)));
    expect(cache.revision, 4);

    cache.invalidate();
    expect(cache.atlas, isNull);
    expect(cache.revision, 5);

    final lowResolutionAtlas = await cache.rebuild(fixture, pixelRatio: 1.5);
    expect(lowResolutionAtlas, isNotNull);
    expect(lowResolutionAtlas!.pixelRatio, 1.5);
    expect(
      lowResolutionAtlas.estimatedTextureBytes,
      lessThan(threeXTextureBytes),
    );
    expect(cache.revision, 6);
    cache.invalidate();
    expect(cache.revision, 7);
    fixture.dispose();
  });

  testWidgets('text atlas can cache a visible subset', (tester) async {
    final fixture = BenchmarkFixture.standard();
    final cache = BenchmarkLabelAtlasCache();
    final atlas = await cache.rebuild(
      fixture,
      pixelRatio: 6,
      nodeIds: const [42, 43, 62, 63, 82, 83],
    );

    expect(atlas, isNotNull);
    expect(atlas!.pixelRatio, 6);
    expect(atlas.entries.keys, unorderedEquals([42, 43, 62, 63, 82, 83]));
    expect(atlas.pages, hasLength(1));
    expect(atlas.estimatedTextureBytes, lessThan(8 * 1024 * 1024));

    cache.dispose();
    fixture.dispose();
  });

  test('command-line benchmark configuration is parsed deterministically', () {
    final config = BenchmarkRunConfig.fromArguments(const [
      '--autorun',
      '--variant=cached_text_atlas_adaptive_no_effects',
      r'--output=E:\benchmarks\flutter.txt',
      '--preview-scale=1.25',
      '--atlas-pixel-ratio=1.5',
    ]);

    expect(config.autoRun, isTrue);
    expect(config.variant, BenchmarkVariant.cachedTextAtlasAdaptiveNoEffects);
    expect(config.outputPath, r'E:\benchmarks\flutter.txt');
    expect(config.previewScale, 1.25);
    expect(config.atlasPixelRatioOverride, 1.5);
    expect(config.isQualityPreview, isTrue);
  });

  test('quality preview rejects unsupported values', () {
    expect(
      () => BenchmarkRunConfig.fromArguments(const ['--preview-scale=3']),
      throwsFormatException,
    );
    expect(
      () => BenchmarkRunConfig.fromArguments(const ['--atlas-pixel-ratio=2']),
      throwsFormatException,
    );
  });

  testWidgets('benchmark controls and scenario are visible', (tester) async {
    await tester.pumpWidget(const BenchmarkApp());

    expect(find.text('VECTORY · FLUTTER CANVAS BENCHMARK'), findsOneWidget);
    expect(find.textContaining('200 objetos'), findsOneWidget);
    expect(find.text('Ejecutar 20 s'), findsOneWidget);
    expect(find.text('Copiar resumen'), findsOneWidget);
    expect(find.text('Copiar CSV'), findsOneWidget);
    expect(find.text('Escena completa'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
