import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'lab_controller.dart';
import 'shadow_raster_cache.dart';

enum LabBackground { white, light, dark, transparent }

const labBoardSize = Size(960, 640);

final class EffectsSceneRenderer {
  EffectsSceneRenderer({int? rasterByteLimit})
    : rasterCache = ShadowRasterCache(
        byteLimit:
            rasterByteLimit ??
            (defaultTargetPlatform == TargetPlatform.android ? 48 : 96) *
                1024 *
                1024,
      );
  final ShadowRasterCache rasterCache;
  final _cache = <Object, OuterShadowDrawing>{};
  final _outlines = <(DocumentNode, TextBorderTarget), Path>{};
  int hits = 0, misses = 0, lastCpuUs = 0;
  int get entries => _cache.length;
  int get cacheBytes =>
      rasterCache.bytes +
      _cache.values.fold(0, (sum, d) => sum + d.approximateBytes);
  void dispose() {
    rasterCache.dispose();
    for (final drawing in _cache.values) {
      drawing.dispose();
    }
    _cache.clear();
    _outlines.clear();
  }

  int _sourceOpacity(DocumentNode n) => switch (n) {
    RectangleNode() => n.fill.value >> 24,
    TextNode() => n.color.value >> 24,
    ShapeNode() => n.fill.value >> 24,
    _ => 255,
  };

  Object _effectKey(DocumentNode n, OuterShadow shadow) {
    if (shadow.kind == ShadowKind.traditional) return (n, shadow);
    // Studio projection is translation invariant. Its source alpha and local
    // geometry matter; identity, source RGB and borders do not affect the mask.
    final Object geometry = switch (n) {
      RectangleNode() => ('rectangle', n.size, n.cornerRadii),
      ShapeNode() => ('shape', n.size, n.kind),
      TextNode() => ('text', n.size, n.text, n.fontSize),
      // Keep future unsupported node variants conservative rather than sharing
      // them by a guessed geometry contract.
      _ => n,
    };
    return (
      geometry,
      n.rotationRadians,
      gradientOf(n),
      _sourceOpacity(n),
      shadow,
    );
  }

  Path _outline(DocumentNode n, TextBorderTarget target) {
    final key = (n, target);
    if (_outlines.length >= 128 && !_outlines.containsKey(key)) {
      _outlines.remove(_outlines.keys.first);
    }
    return _outlines.putIfAbsent(key, () => nodeEffectOutline(n, target));
  }

  Rect _sourcePaintBounds(DocumentNode n) {
    final world = n.worldBounds;
    var bounds = Rect.fromLTWH(
      world.left,
      world.top,
      world.width,
      world.height,
    );
    if (n is TextNode) {
      var glyphBounds = _outline(n, TextBorderTarget.glyphs).getBounds();
      if (n.rotationRadians != 0) {
        final center = n.center;
        final transform = Matrix4.identity()
          ..translateByDouble(center.x, center.y, 0, 1)
          ..rotateZ(n.rotationRadians)
          ..translateByDouble(-center.x, -center.y, 0, 1);
        glyphBounds = MatrixUtils.transformRect(transform, glyphBounds);
      }
      bounds = bounds.expandToInclude(glyphBounds);
    }
    // Exterior borders and glyphs can exceed the declared node box. Round
    // joins/caps and rotation remain inside this conservative width margin.
    final borderMargin = bordersOf(n).fold<double>(
      0,
      (margin, border) => math.max(margin, border.widths.maximum * 2),
    );
    return bounds.inflate(borderMargin + 1);
  }

  void paint(
    Canvas canvas,
    List<DocumentNode> nodes,
    EffectsLabController controller,
    LabBackground background, {
    bool showEffects = true,
    bool checker = true,
    double movement = 0,
    bool retained = true,
    double? rasterScale,
    Rect? visibleBounds,
  }) {
    final watch = Stopwatch()..start();
    // Drop obsolete styles/sources first, including their GPU derivatives.
    // Admission never evicts another currently visible effect to avoid churn.
    final active = {
      if (showEffects && retained)
        for (final n in nodes)
          if (n.visible)
            for (final shadow in controller.shadows(n.id))
              if (shadow.enabled && shadow.color.value >> 24 != 0)
                _effectKey(n, shadow),
    };
    if (retained) {
      for (final key
          in _cache.keys.where((key) => !active.contains(key)).toList()) {
        final drawing = _cache.remove(key)!;
        rasterCache.remove(drawing);
        drawing.dispose();
      }
    }
    final rect = Offset.zero & labBoardSize;
    final visible = visibleBounds == null || !visibleBounds.isFinite
        ? rect
        : rect.intersect(visibleBounds);
    if (visible.isEmpty) {
      watch.stop();
      lastCpuUs = watch.elapsedMicroseconds;
      return;
    }
    final movementOffset = Offset(math.sin(movement) * 18, 0);
    final sourceViewport = visible.shift(-movementOffset);
    if (retained && rasterScale != null) {
      final owners = <OuterShadowDrawing>{};
      for (final n in nodes) {
        if (!n.visible || !showEffects) continue;
        for (final (index, shadow) in controller.shadows(n.id).indexed) {
          if (!shadow.enabled || shadow.kind == ShadowKind.traditional) {
            continue;
          }
          if (controller.editingNode == n.id &&
              controller.editingIndex == index) {
            continue;
          }
          final drawing = _cache[_effectKey(n, shadow)];
          if (drawing != null &&
              drawing.bounds
                  .shift(Offset(n.position.x, n.position.y))
                  .overlaps(sourceViewport)) {
            owners.add(drawing);
          }
        }
      }
      rasterCache.retainOnly(owners);
    }
    canvas.save();
    canvas.clipRect(rect);
    canvas.clipRect(visible);
    if (background == LabBackground.transparent) {
      if (checker) {
        for (var y = 0; y < 640; y += 24) {
          for (var x = 0; x < 960; x += 24) {
            canvas.drawRect(
              Rect.fromLTWH(x.toDouble(), y.toDouble(), 24, 24),
              Paint()
                ..color = Color(
                  (x ~/ 24 + y ~/ 24).isEven ? 0xffe2e3e8 : 0xffbfc1ca,
                ),
            );
          }
        }
      }
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..color = Color(switch (background) {
            LabBackground.white => 0xffffffff,
            LabBackground.light => 0xfff3f3f7,
            LabBackground.dark => 0xff24242a,
            LabBackground.transparent => 0x00000000,
          }),
      );
    }
    canvas.translate(movementOffset.dx, movementOffset.dy);
    for (final n in nodes) {
      if (!n.visible) continue;
      if (showEffects) {
        for (final (index, shadow) in controller.shadows(n.id).indexed) {
          if (!shadow.enabled || shadow.color.value >> 24 == 0) continue;
          final key = _effectKey(n, shadow);
          var drawing = retained ? _cache.remove(key) : null;
          if (drawing == null) {
            misses++;
            // Both retained and reference paths compile the same local source.
            // Only reuse and screen-resolution derivatives differ between them.
            final sourceNode = shadow.kind != ShadowKind.traditional
                ? n.movedTo(const Vec2(0, 0))
                : n;
            final opacity = _sourceOpacity(sourceNode);
            final alpha = ((shadow.color.value >> 24) * opacity / 255).round();
            final outline = _outline(sourceNode, shadow.textTarget);
            Float64List? sourceTransform;
            final fillBounds = Rect.fromLTWH(
              sourceNode.position.x,
              sourceNode.position.y,
              sourceNode.size.width,
              sourceNode.size.height,
            );
            if (shadow.kind != ShadowKind.traditional &&
                sourceNode.rotationRadians != 0) {
              final center = sourceNode.center;
              final transform = Matrix4.identity()
                ..translateByDouble(center.x, center.y, 0, 1)
                ..rotateZ(sourceNode.rotationRadians)
                ..translateByDouble(-center.x, -center.y, 0, 1);
              sourceTransform = transform.storage;
            }
            drawing = OuterShadowDrawing.compile(
              outline,
              fillBounds,
              shadow.copyWith(
                color: ArgbColor(
                  (alpha << 24) | (shadow.color.value & 0xffffff),
                ),
              ),
              sourceGradient: gradientOf(sourceNode),
              sourceFillBounds: fillBounds,
              sourceTransform: sourceTransform,
            );
          } else {
            hits++;
          }
          if (retained) {
            _cache[key] = drawing;
            while (_cache.length > 128) {
              final old = _cache.remove(_cache.keys.first)!;
              rasterCache.remove(old);
              old.dispose();
            }
          }
          // Cull by the complete projected effect, not by its source box: a
          // shadow can enter the viewport while its object remains outside.
          // Traditional drawing.bounds does not include its blur, so that
          // path deliberately relies on the global clip instead.
          if (shadow.kind != ShadowKind.traditional &&
              !drawing.bounds
                  .shift(Offset(n.position.x, n.position.y))
                  .overlaps(sourceViewport)) {
            if (!retained) drawing.dispose();
            continue;
          }
          canvas.save();
          if (shadow.kind != ShadowKind.traditional) {
            canvas.translate(n.position.x, n.position.y);
          } else {
            final center = n.center;
            canvas.translate(center.x, center.y);
            canvas.rotate(n.rotationRadians);
            canvas.translate(-center.x, -center.y);
          }
          if (!(retained &&
              shadow.kind != ShadowKind.traditional &&
              rasterScale != null &&
              // A live property gesture changes every frame. Native filters
              // avoid repeatedly allocating/uploading disposable images; the
              // stable surrounding objects still reuse their derivatives.
              !(controller.editingNode == n.id &&
                  controller.editingIndex == index) &&
              rasterCache.draw(canvas, drawing, rasterScale))) {
            drawing.draw(canvas);
          }
          canvas.restore();
          if (!retained) drawing.dispose();
        }
      }
      if (!_sourcePaintBounds(n).overlaps(sourceViewport)) continue;
      if (n is TextNode) {
        canvas.save();
        final center = n.center;
        canvas.translate(center.x, center.y);
        canvas.rotate(n.rotationRadians);
        canvas.translate(-center.x, -center.y);
        canvas.drawPath(
          _outline(n, TextBorderTarget.glyphs),
          nodeFillPaint(
            n,
            n.color,
            Rect.fromLTWH(
              n.position.x,
              n.position.y,
              n.size.width,
              n.size.height,
            ),
          ),
        );
        paintNodeBorder(canvas, n);
        canvas.restore();
      } else {
        paintDocumentNode(canvas, n);
      }
    }
    canvas.restore();
    watch.stop();
    lastCpuUs = watch.elapsedMicroseconds;
  }
}

final class LabScenePainter extends CustomPainter {
  LabScenePainter({
    required this.renderer,
    required this.nodes,
    required this.controller,
    required this.background,
    required this.showEffects,
    required this.motion,
    required this.camera,
    required this.devicePixelRatio,
    required this.viewportSize,
  }) : super(repaint: Listenable.merge([controller, motion, camera]));
  final EffectsSceneRenderer renderer;
  final List<DocumentNode> nodes;
  final EffectsLabController controller;
  final LabBackground background;
  final bool showEffects;
  final Animation<double> motion;
  final ValueListenable<Matrix4> camera;
  final double devicePixelRatio;
  final Size viewportSize;
  @override
  void paint(Canvas canvas, Size size) {
    final inverse = Matrix4.copy(camera.value);
    final determinant = inverse.invert();
    final visibleBounds = determinant == 0
        ? null
        : MatrixUtils.transformRect(inverse, Offset.zero & viewportSize);
    renderer.paint(
      canvas,
      nodes,
      controller,
      background,
      showEffects: showEffects,
      movement: motion.value * math.pi * 2,
      rasterScale: camera.value.getMaxScaleOnAxis() * devicePixelRatio,
      visibleBounds: visibleBounds,
    );
  }

  @override
  bool shouldRepaint(LabScenePainter old) =>
      nodes != old.nodes ||
      background != old.background ||
      devicePixelRatio != old.devicePixelRatio ||
      viewportSize != old.viewportSize ||
      showEffects != old.showEffects;
}
