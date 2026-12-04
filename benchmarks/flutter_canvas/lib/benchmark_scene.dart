import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum BenchmarkVariant {
  full('Escena completa', 'full'),
  cachedText('Completa + texto caché', 'cached_text'),
  cachedTextNoEffects('Texto caché + sin efectos', 'cached_text_no_effects'),
  cachedTextOnlyNoEffects('Solo texto cacheado', 'cached_text_only_no_effects'),
  cachedTextAtlasNoEffects(
    'Atlas de texto + sin efectos',
    'cached_text_atlas_no_effects',
  ),
  cachedTextAtlasActiveRebuildNoEffects(
    'Atlas 1024 px + rebuild activo',
    'cached_text_atlas_active_rebuild_no_effects',
  ),
  cachedTextAtlasDirtyLabelNoEffects(
    'Atlas 1024 px + etiqueta viva',
    'cached_text_atlas_dirty_label_no_effects',
  ),
  cachedTextAtlasAdaptiveNoEffects(
    'Atlas adaptativo + sin efectos',
    'cached_text_atlas_adaptive_no_effects',
  ),
  cachedTextAtlasAdaptiveTransitionNoEffects(
    'Atlas adaptativo + transición 3x→6x',
    'cached_text_atlas_adaptive_transition_no_effects',
  ),
  cachedTextAtlasAdaptiveVisibleTransitionNoEffects(
    'Atlas adaptativo + 6x visible',
    'cached_text_atlas_adaptive_visible_transition_no_effects',
  ),
  cachedTextAtlasAdaptiveLiveTransitionNoEffects(
    'Atlas adaptativo + texto vivo a zoom alto',
    'cached_text_atlas_adaptive_live_transition_no_effects',
  ),
  cachedTextAtlasAdaptiveLiveTransitionEffects(
    'Atlas adaptativo + texto vivo + efectos',
    'cached_text_atlas_adaptive_live_transition_effects',
  ),
  editorInteractionEffects(
    'Interacción editor + texto vivo + efectos',
    'editor_interaction_effects',
  ),
  touchInputEffects(
    'Entrada táctil Android + texto vivo + efectos',
    'touch_input_effects',
  ),
  cachedTextAtlas512NoEffects(
    'Atlas texto 512 px + sin efectos',
    'cached_text_atlas_512_no_effects',
  ),
  cachedTextAtlas768NoEffects(
    'Atlas texto 768 px + sin efectos',
    'cached_text_atlas_768_no_effects',
  ),
  rasterOnlyNoEffects('Solo imágenes raster', 'raster_only_no_effects'),
  noEffects('Sin blur/capas', 'no_effects'),
  geometryOnly('Solo geometría', 'geometry_only');

  const BenchmarkVariant(this.label, this.reportValue);

  final String label;
  final String reportValue;

  bool get usesEffects =>
      this == full ||
      this == cachedText ||
      this == cachedTextAtlasAdaptiveLiveTransitionEffects ||
      this == editorInteractionEffects ||
      this == touchInputEffects;

  bool get usesText => this != geometryOnly && this != rasterOnlyNoEffects;

  bool get usesRaster =>
      this != geometryOnly && this != cachedTextOnlyNoEffects;

  bool get usesCachedText =>
      this == cachedText ||
      this == cachedTextNoEffects ||
      this == cachedTextOnlyNoEffects ||
      this == cachedTextAtlasNoEffects ||
      this == cachedTextAtlasActiveRebuildNoEffects ||
      this == cachedTextAtlasDirtyLabelNoEffects ||
      this == cachedTextAtlasAdaptiveNoEffects ||
      this == cachedTextAtlasAdaptiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveVisibleTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionEffects ||
      this == editorInteractionEffects ||
      this == touchInputEffects ||
      this == cachedTextAtlas512NoEffects ||
      this == cachedTextAtlas768NoEffects;

  bool get usesTextAtlas =>
      this == cachedTextAtlasNoEffects ||
      this == cachedTextAtlasActiveRebuildNoEffects ||
      this == cachedTextAtlasDirtyLabelNoEffects ||
      this == cachedTextAtlasAdaptiveNoEffects ||
      this == cachedTextAtlasAdaptiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveVisibleTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionEffects ||
      this == editorInteractionEffects ||
      this == touchInputEffects ||
      this == cachedTextAtlas512NoEffects ||
      this == cachedTextAtlas768NoEffects;

  bool get rebuildsAtlasDuringMeasurement =>
      this == cachedTextAtlasActiveRebuildNoEffects;

  bool get paintsSelectedLabelLive =>
      this == cachedTextAtlasDirtyLabelNoEffects;

  bool get usesAdaptiveAtlasQuality =>
      this == cachedTextAtlasAdaptiveNoEffects ||
      this == cachedTextAtlasAdaptiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveVisibleTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionEffects ||
      this == editorInteractionEffects;

  bool get runsAtlasQualityTransition =>
      this == cachedTextAtlasAdaptiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveVisibleTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionEffects ||
      this == editorInteractionEffects;

  bool get usesVisibleAtlasQualityOverlay =>
      this == cachedTextAtlasAdaptiveVisibleTransitionNoEffects;

  bool get usesLiveTextQualityFallback =>
      this == cachedTextAtlasAdaptiveLiveTransitionNoEffects ||
      this == cachedTextAtlasAdaptiveLiveTransitionEffects ||
      this == editorInteractionEffects ||
      this == touchInputEffects;

  bool get runsEditorInteractionScript => this == editorInteractionEffects;

  bool get recordsTouchInput => this == touchInputEffects;

  int get atlasPageLimitPx => switch (this) {
    cachedTextAtlas512NoEffects => 512,
    cachedTextAtlas768NoEffects => 768,
    _ => 1024,
  };
}

class BenchmarkNode {
  const BenchmarkNode({
    required this.id,
    required this.bounds,
    required this.color,
    required this.rotation,
  });

  final int id;
  final Rect bounds;
  final Color color;
  final double rotation;
}

class BenchmarkFixture {
  BenchmarkFixture(this.nodes, this.cachedLabels);

  final List<BenchmarkNode> nodes;
  final Map<int, TextPainter> cachedLabels;

  factory BenchmarkFixture.standard() {
    const palette = [
      Color(0xFF37B8D4),
      Color(0xFF7057D9),
      Color(0xFFF472B6),
      Color(0xFFF59E0B),
      Color(0xFF4ADE80),
    ];
    final nodes = List.generate(200, (index) {
      final column = index % 20;
      final row = index ~/ 20;
      final width = 104.0 + (index % 4) * 7;
      final height = 76.0 + (index % 3) * 9;
      return BenchmarkNode(
        id: index,
        bounds: Rect.fromLTWH(column * 154.0, row * 126.0, width, height),
        color: palette[index % palette.length],
        rotation: ((index % 7) - 3) * 0.012,
      );
    }, growable: false);
    final labels = <int, TextPainter>{};
    for (final node in nodes) {
      labels[node.id] = TextPainter(
        text: TextSpan(
          text: 'Objeto ${node.id + 1}',
          style: benchmarkLabelStyle,
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: node.bounds.width - 16);
    }
    return BenchmarkFixture(nodes, labels);
  }

  void updateLabel(int nodeId, String text) {
    final node = nodes[nodeId];
    final replacement = TextPainter(
      text: TextSpan(text: text, style: benchmarkLabelStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: node.bounds.width - 16);
    cachedLabels[nodeId]?.dispose();
    cachedLabels[nodeId] = replacement;
  }

  void dispose() {
    for (final label in cachedLabels.values) {
      label.dispose();
    }
  }
}

class BenchmarkLabelAtlasEntry {
  const BenchmarkLabelAtlasEntry({
    required this.pageIndex,
    required this.sourceRect,
    required this.destinationRect,
  });

  final int pageIndex;
  final Rect sourceRect;
  final Rect destinationRect;
}

class _RenderedAtlasPage {
  const _RenderedAtlasPage({required this.image, required this.entries});

  final ui.Image image;
  final Map<int, BenchmarkLabelAtlasEntry> entries;
}

class _BenchmarkLabelAtlasPageUpdate {
  const _BenchmarkLabelAtlasPageUpdate({
    required this.pageIndex,
    required this.rendered,
    required this.buildDuration,
  });

  final int pageIndex;
  final _RenderedAtlasPage rendered;
  final Duration buildDuration;

  void dispose() => rendered.image.dispose();
}

class BenchmarkLabelAtlas {
  BenchmarkLabelAtlas({
    required this.pages,
    required this.entries,
    required this.pixelRatio,
    required this.pageLimitPx,
    required this.buildDuration,
    required this.cellWidthPx,
    required this.cellHeightPx,
    required this.columnsPerPage,
    required this.itemsPerPage,
    required this.pageNodeIds,
  });

  final List<ui.Image> pages;
  final Map<int, BenchmarkLabelAtlasEntry> entries;
  final double pixelRatio;
  final int pageLimitPx;
  final Duration buildDuration;
  final int cellWidthPx;
  final int cellHeightPx;
  final int columnsPerPage;
  final int itemsPerPage;
  final List<List<int>> pageNodeIds;

  int get texturePixels =>
      pages.fold(0, (total, page) => total + page.width * page.height);

  int get estimatedTextureBytes => texturePixels * 4;

  int get maximumPageWidthPx =>
      pages.fold(0, (maximum, page) => math.max(maximum, page.width));

  int get maximumPageHeightPx =>
      pages.fold(0, (maximum, page) => math.max(maximum, page.height));

  static Future<BenchmarkLabelAtlas> build(
    BenchmarkFixture fixture, {
    double pixelRatio = 3,
    int pageLimitPx = 1024,
    Iterable<int>? nodeIds,
    Duration pageYield = Duration.zero,
  }) async {
    if (pixelRatio <= 0) {
      throw ArgumentError.value(pixelRatio, 'pixelRatio', 'must be positive');
    }
    if (pageLimitPx <= 0) {
      throw ArgumentError.value(pageLimitPx, 'pageLimitPx', 'must be positive');
    }
    final stopwatch = Stopwatch()..start();
    const paddingPx = 2;
    final maximumLabelWidth = fixture.cachedLabels.values.fold<double>(
      0,
      (value, label) => label.width > value ? label.width : value,
    );
    final maximumLabelHeight = fixture.cachedLabels.values.fold<double>(
      0,
      (value, label) => label.height > value ? label.height : value,
    );
    final cellWidthPx = (maximumLabelWidth * pixelRatio).ceil() + paddingPx * 2;
    final cellHeightPx =
        (maximumLabelHeight * pixelRatio).ceil() + paddingPx * 2;
    if (cellWidthPx > pageLimitPx || cellHeightPx > pageLimitPx) {
      throw StateError(
        'Atlas cell ${cellWidthPx}x$cellHeightPx exceeds page limit '
        '${pageLimitPx}px',
      );
    }
    final columnsPerPage = math.max(1, pageLimitPx ~/ cellWidthPx);
    final rowsPerPage = math.max(1, pageLimitPx ~/ cellHeightPx);
    final itemsPerPage = columnsPerPage * rowsPerPage;
    final orderedNodeIds = List<int>.unmodifiable(
      nodeIds ?? fixture.nodes.map((node) => node.id),
    );
    if (orderedNodeIds.isEmpty) {
      throw ArgumentError.value(nodeIds, 'nodeIds', 'must not be empty');
    }
    final entries = <int, BenchmarkLabelAtlasEntry>{};
    final pages = <ui.Image>[];
    final pageNodeIds = <List<int>>[];

    for (
      var pageStart = 0;
      pageStart < orderedNodeIds.length;
      pageStart += itemsPerPage
    ) {
      final pageItemCount = math.min(
        itemsPerPage,
        orderedNodeIds.length - pageStart,
      );
      final nodesOnPage = orderedNodeIds.sublist(
        pageStart,
        pageStart + pageItemCount,
      );
      final pageColumns = math.min(columnsPerPage, pageItemCount);
      final pageRows = (pageItemCount / columnsPerPage).ceil();
      final pageWidthPx = pageColumns * cellWidthPx;
      final pageHeightPx = pageRows * cellHeightPx;
      final rendered = await _renderPage(
        fixture: fixture,
        pageIndex: pages.length,
        nodeIds: nodesOnPage,
        pageWidthPx: pageWidthPx,
        pageHeightPx: pageHeightPx,
        cellWidthPx: cellWidthPx,
        cellHeightPx: cellHeightPx,
        columnsPerPage: columnsPerPage,
        pixelRatio: pixelRatio,
        paddingPx: paddingPx,
      );
      pages.add(rendered.image);
      pageNodeIds.add(List<int>.unmodifiable(nodesOnPage));
      entries.addAll(rendered.entries);
      if (pageYield > Duration.zero &&
          pageStart + pageItemCount < orderedNodeIds.length) {
        await Future<void>.delayed(pageYield);
      }
    }

    stopwatch.stop();
    return BenchmarkLabelAtlas(
      pages: List.of(pages),
      entries: Map<int, BenchmarkLabelAtlasEntry>.of(entries),
      pixelRatio: pixelRatio,
      pageLimitPx: pageLimitPx,
      buildDuration: stopwatch.elapsed,
      cellWidthPx: cellWidthPx,
      cellHeightPx: cellHeightPx,
      columnsPerPage: columnsPerPage,
      itemsPerPage: itemsPerPage,
      pageNodeIds: List<List<int>>.unmodifiable(pageNodeIds),
    );
  }

  static Future<_RenderedAtlasPage> _renderPage({
    required BenchmarkFixture fixture,
    required int pageIndex,
    required List<int> nodeIds,
    required int pageWidthPx,
    required int pageHeightPx,
    required int cellWidthPx,
    required int cellHeightPx,
    required int columnsPerPage,
    required double pixelRatio,
    required int paddingPx,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixelRatio);
    final entries = <int, BenchmarkLabelAtlasEntry>{};
    for (var localIndex = 0; localIndex < nodeIds.length; localIndex++) {
      final node = fixture.nodes[nodeIds[localIndex]];
      final label = fixture.cachedLabels[node.id]!;
      final labelWidthPx = (label.width * pixelRatio).ceil();
      final labelHeightPx = (label.height * pixelRatio).ceil();
      if (labelWidthPx + paddingPx * 2 > cellWidthPx ||
          labelHeightPx + paddingPx * 2 > cellHeightPx) {
        throw StateError('Label ${node.id} no longer fits atlas cell');
      }
      final leftPx = (localIndex % columnsPerPage) * cellWidthPx + paddingPx;
      final topPx = (localIndex ~/ columnsPerPage) * cellHeightPx + paddingPx;
      label.paint(canvas, Offset(leftPx / pixelRatio, topPx / pixelRatio));
      final local = Rect.fromCenter(
        center: Offset.zero,
        width: node.bounds.width,
        height: node.bounds.height,
      );
      entries[node.id] = BenchmarkLabelAtlasEntry(
        pageIndex: pageIndex,
        sourceRect: Rect.fromLTWH(
          leftPx.toDouble(),
          topPx.toDouble(),
          label.width * pixelRatio,
          label.height * pixelRatio,
        ),
        destinationRect: Rect.fromLTWH(
          local.left + 8,
          local.bottom - label.height - 8,
          label.width,
          label.height,
        ),
      );
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(pageWidthPx, pageHeightPx);
      return _RenderedAtlasPage(image: image, entries: entries);
    } finally {
      picture.dispose();
    }
  }

  Future<_BenchmarkLabelAtlasPageUpdate> _preparePageUpdate(
    BenchmarkFixture fixture,
    int nodeId,
  ) async {
    final pageIndex = entries[nodeId]!.pageIndex;
    final nodesOnPage = pageNodeIds[pageIndex];
    final pageItemCount = nodesOnPage.length;
    final pageColumns = math.min(columnsPerPage, pageItemCount);
    final pageRows = (pageItemCount / columnsPerPage).ceil();
    final stopwatch = Stopwatch()..start();
    final rendered = await _renderPage(
      fixture: fixture,
      pageIndex: pageIndex,
      nodeIds: nodesOnPage,
      pageWidthPx: pageColumns * cellWidthPx,
      pageHeightPx: pageRows * cellHeightPx,
      cellWidthPx: cellWidthPx,
      cellHeightPx: cellHeightPx,
      columnsPerPage: columnsPerPage,
      pixelRatio: pixelRatio,
      paddingPx: 2,
    );
    stopwatch.stop();
    return _BenchmarkLabelAtlasPageUpdate(
      pageIndex: pageIndex,
      rendered: rendered,
      buildDuration: stopwatch.elapsed,
    );
  }

  void _applyPageUpdate(_BenchmarkLabelAtlasPageUpdate update) {
    final previous = pages[update.pageIndex];
    pages[update.pageIndex] = update.rendered.image;
    for (final entry in update.rendered.entries.entries) {
      entries[entry.key] = entry.value;
    }
    previous.dispose();
  }

  void dispose() {
    for (final page in pages) {
      page.dispose();
    }
  }
}

class BenchmarkLabelAtlasCache {
  BenchmarkLabelAtlas? _atlas;
  int _revision = 0;
  Duration? _lastPageBuildDuration;

  BenchmarkLabelAtlas? get atlas => _atlas;
  int get revision => _revision;
  Duration? get lastPageBuildDuration => _lastPageBuildDuration;

  Future<BenchmarkLabelAtlas?> rebuild(
    BenchmarkFixture fixture, {
    double pixelRatio = 3,
    int pageLimitPx = 1024,
    Iterable<int>? nodeIds,
    Duration pageYield = Duration.zero,
  }) async {
    final requestedRevision = ++_revision;
    final replacement = await BenchmarkLabelAtlas.build(
      fixture,
      pixelRatio: pixelRatio,
      pageLimitPx: pageLimitPx,
      nodeIds: nodeIds,
      pageYield: pageYield,
    );
    if (requestedRevision != _revision) {
      replacement.dispose();
      return null;
    }
    final previous = _atlas;
    _atlas = replacement;
    _lastPageBuildDuration = null;
    previous?.dispose();
    return replacement;
  }

  Future<Duration?> rebuildPageForNode(
    BenchmarkFixture fixture,
    int nodeId,
  ) async {
    final current = _atlas;
    if (current == null) return null;
    final requestedRevision = ++_revision;
    final update = await current._preparePageUpdate(fixture, nodeId);
    if (requestedRevision != _revision || _atlas != current) {
      update.dispose();
      return null;
    }
    current._applyPageUpdate(update);
    _lastPageBuildDuration = update.buildDuration;
    return update.buildDuration;
  }

  void cancelPendingRebuild() {
    _revision++;
  }

  void invalidate() {
    _revision++;
    _atlas?.dispose();
    _atlas = null;
    _lastPageBuildDuration = null;
  }

  void dispose() => invalidate();
}

final benchmarkLabelStyle = TextStyle(
  color: Colors.white.withValues(alpha: 0.92),
  fontSize: 13,
  fontWeight: FontWeight.w600,
);

class BenchmarkSceneController extends ChangeNotifier {
  BenchmarkSceneController(this.fixture);

  final BenchmarkFixture fixture;
  Offset pan = const Offset(36, 130);
  double scale = 0.62;
  int? selectedId;
  int? liveAtlasLabelId;
  bool paintAllAtlasLabelsLive = false;
  Offset selectedDelta = Offset.zero;
  BenchmarkVariant variant = BenchmarkVariant.full;

  Offset screenToWorld(Offset point) => (point - pan) / scale;

  int? hitTest(Offset worldPoint) {
    for (final node in fixture.nodes.reversed) {
      final delta = node.id == selectedId ? selectedDelta : Offset.zero;
      if (node.bounds.shift(delta).inflate(5).contains(worldPoint)) {
        return node.id;
      }
    }
    return null;
  }

  void select(int id) {
    if (selectedId != id) {
      selectedId = id;
      selectedDelta = Offset.zero;
      notifyListeners();
    }
  }

  void moveSelected(Offset delta) {
    selectedDelta = delta;
    notifyListeners();
  }

  void editLabel(int id, String text) {
    fixture.updateLabel(id, text);
    notifyListeners();
  }

  void setLiveAtlasLabel(int? id) {
    if (liveAtlasLabelId == id) return;
    liveAtlasLabelId = id;
    notifyListeners();
  }

  void setPaintAllAtlasLabelsLive(bool value) {
    if (paintAllAtlasLabelsLive == value) return;
    paintAllAtlasLabelsLive = value;
    notifyListeners();
  }

  void setVariant(BenchmarkVariant value) {
    if (variant == value) return;
    variant = value;
    notifyListeners();
  }

  void setViewAround({
    required Offset screenPoint,
    required Offset worldAnchor,
    required double scale,
  }) {
    this.scale = scale;
    pan = screenPoint - worldAnchor * scale;
    notifyListeners();
  }

  void setAutomatedView({
    required Offset pan,
    required double scale,
    required int? selectedId,
    required Offset selectedDelta,
  }) {
    this.pan = pan;
    this.scale = scale;
    this.selectedId = selectedId;
    this.selectedDelta = selectedDelta;
    notifyListeners();
  }

  void setPreviewView({required double scale, required Size viewportSize}) {
    final focus = fixture.nodes[84].bounds.center;
    this.scale = scale;
    pan = viewportSize.center(Offset.zero) - focus * scale;
    selectedId = null;
    selectedDelta = Offset.zero;
    notifyListeners();
  }

  List<int> visibleNodeIds(Size viewportSize) {
    final viewport = Rect.fromLTWH(
      -pan.dx / scale,
      -pan.dy / scale,
      viewportSize.width / scale,
      viewportSize.height / scale,
    ).inflate(170);
    return <int>[
      for (final node in fixture.nodes)
        if (viewport.overlaps(node.bounds.inflate(32))) node.id,
    ];
  }

  @override
  void dispose() {
    fixture.dispose();
    super.dispose();
  }
}

class BenchmarkScenePainter extends CustomPainter {
  BenchmarkScenePainter({
    required this.controller,
    required this.rasterTile,
    required this.labelAtlas,
    this.highResolutionLabelAtlas,
  }) : super(repaint: controller);

  final BenchmarkSceneController controller;
  final ui.Image? rasterTile;
  final BenchmarkLabelAtlas? labelAtlas;
  final BenchmarkLabelAtlas? highResolutionLabelAtlas;
  final Paint _atlasPaint = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size size) {
    _paintBackground(canvas, size);
    canvas.save();
    canvas.translate(controller.pan.dx, controller.pan.dy);
    canvas.scale(controller.scale);

    final viewport = Rect.fromLTWH(
      -controller.pan.dx / controller.scale,
      -controller.pan.dy / controller.scale,
      size.width / controller.scale,
      size.height / controller.scale,
    ).inflate(170);

    for (final node in controller.fixture.nodes) {
      final delta = node.id == controller.selectedId
          ? controller.selectedDelta
          : Offset.zero;
      final bounds = node.bounds.shift(delta);
      if (!viewport.overlaps(bounds.inflate(32))) continue;
      _paintNode(canvas, node, bounds);
    }
    canvas.restore();
  }

  void _paintBackground(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF080B12),
    );
    const gap = 32.0;
    final gridPaint = Paint()
      ..color = const Color(0xFF182033)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  void _paintNode(Canvas canvas, BenchmarkNode node, Rect bounds) {
    canvas.save();
    canvas.translate(bounds.center.dx, bounds.center.dy);
    canvas.rotate(node.rotation);
    final local = Rect.fromCenter(
      center: Offset.zero,
      width: bounds.width,
      height: bounds.height,
    );

    final variant = controller.variant;
    if (variant.usesEffects && node.id % 11 == 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          local.shift(const Offset(4, 6)),
          const Radius.circular(15),
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }

    final usesLayer = variant.usesEffects && node.id % 7 == 0;
    if (usesLayer) {
      canvas.saveLayer(
        local.inflate(4),
        Paint()..color = Colors.white.withValues(alpha: 0.78),
      );
    }

    _paintNodeBody(canvas, node, local);

    if (variant.usesRaster) {
      _paintRasterContent(canvas, node, local);
    }

    if (variant.usesText) {
      final cachedLabel = controller.fixture.cachedLabels[node.id]!;
      final atlas = labelAtlas;
      final highResolutionAtlas = highResolutionLabelAtlas;
      final paintsLabelLive =
          controller.paintAllAtlasLabelsLive ||
          node.id == controller.liveAtlasLabelId;
      if (variant.usesTextAtlas && atlas != null && !paintsLabelLive) {
        final highResolutionEntry = highResolutionAtlas?.entries[node.id];
        final effectiveAtlas = highResolutionEntry == null
            ? atlas
            : highResolutionAtlas!;
        final entry = highResolutionEntry ?? atlas.entries[node.id]!;
        canvas.drawImageRect(
          effectiveAtlas.pages[entry.pageIndex],
          entry.sourceRect,
          entry.destinationRect,
          _atlasPaint,
        );
      } else {
        final textPainter = variant.usesCachedText
            ? cachedLabel
            : (TextPainter(
                text: TextSpan(
                  text: 'Objeto ${node.id + 1}',
                  style: benchmarkLabelStyle,
                ),
                textDirection: TextDirection.ltr,
                maxLines: 1,
              )..layout(maxWidth: local.width - 16));
        textPainter.paint(
          canvas,
          Offset(local.left + 8, local.bottom - textPainter.height - 8),
        );
        if (!variant.usesCachedText) {
          textPainter.dispose();
        }
      }
    }

    if (usesLayer) canvas.restore();

    if (node.id == controller.selectedId) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(local.inflate(5), const Radius.circular(19)),
        Paint()
          ..color = const Color(0xFFE0F7FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 / controller.scale,
      );
      for (final handle in [
        local.topLeft,
        local.topRight,
        local.bottomLeft,
        local.bottomRight,
      ]) {
        canvas.drawCircle(
          handle,
          5 / controller.scale,
          Paint()..color = const Color(0xFFE0F7FF),
        );
      }
    }
    canvas.restore();
  }

  void _paintRasterContent(Canvas canvas, BenchmarkNode node, Rect local) {
    if (node.id % 5 != 0 || rasterTile == null) return;
    final imageRect = Rect.fromLTWH(local.left + 8, local.top + 8, 34, 34);
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(imageRect, const Radius.circular(7)),
    );
    canvas.drawImageRect(
      rasterTile!,
      Rect.fromLTWH(
        0,
        0,
        rasterTile!.width.toDouble(),
        rasterTile!.height.toDouble(),
      ),
      imageRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BenchmarkScenePainter oldDelegate) {
    return oldDelegate.rasterTile != rasterTile ||
        oldDelegate.labelAtlas != labelAtlas;
  }
}

void _paintNodeBody(Canvas canvas, BenchmarkNode node, Rect local) {
  final bodyPaint = Paint()..color = node.color.withValues(alpha: 0.88);
  switch (node.id % 3) {
    case 0:
      canvas.drawRRect(
        RRect.fromRectAndRadius(local, const Radius.circular(16)),
        bodyPaint,
      );
    case 1:
      canvas.drawOval(local, bodyPaint);
    case 2:
      final path = Path()
        ..moveTo(local.left, local.bottom)
        ..lineTo(local.center.dx, local.top)
        ..quadraticBezierTo(
          local.right,
          local.center.dy,
          local.right,
          local.bottom,
        )
        ..close();
      canvas.drawPath(path, bodyPaint);
  }
}
