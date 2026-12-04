import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/model/text_outline.dart';
import '../core/model/vectory_document.dart';
import 'document_canvas_renderer.dart';
import 'document_image_cache.dart';
import 'glass_material.dart';
import 'node_border.dart';

ui.FragmentProgram? _program;
Future<void>? _loading;

/// Application assets are loaded before opening documents, never during paint.
Future<void> ensureDocumentGlassProgram() => _loading ??= () async {
  _program = await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
}();

bool artboardHasGlass(Artboard artboard) =>
    _leaves(artboard.nodes).any((node) => node.glass != null);

Iterable<DocumentNode> _leaves(Iterable<DocumentNode> nodes) sync* {
  for (final node in nodes) {
    if (!node.visible) continue;
    if (node is GroupNode) {
      yield* _leaves(node.children);
    } else {
      yield node;
    }
  }
}

/// Session-owned derivatives. PNG owns a separate instance and budget. Prefixes
/// contain only preceding visible leaves, including glass in earlier groups.
final class DocumentGlassRenderer {
  DocumentGlassRenderer({this.exporting = false});

  final bool exporting;
  final _entries = <String, _GlassEntry>{};
  ui.Picture? _picture;
  Artboard? _artboard;
  double _demand = 0;
  Object? lastError;
  int sceneGenerations = 0;
  int get bytes => _entries.values.fold(0, (sum, entry) => sum + entry.bytes);
  int get backdropGenerations =>
      _entries.values.fold(0, (sum, entry) => sum + entry.backdrop.generations);
  int surfaceGenerations = 0;
  int get byteLimit => (exporting ? 128 : 48) * 1024 * 1024;

  void paint(
    Canvas canvas,
    Artboard artboard, {
    double demand = 1,
    DocumentImageCache? imageCache,
  }) {
    if (!demand.isFinite || demand <= 0) {
      throw ArgumentError.value(demand, 'demand');
    }
    final bucket = math
        .pow(math.sqrt2, (math.log(demand) / math.log(math.sqrt2)).ceil())
        .toDouble();
    if (!identical(_artboard, artboard) || _demand != bucket) {
      _picture?.dispose();
      _picture = null;
      _artboard = artboard;
      _demand = bucket;
      lastError = null;
      try {
        _picture = _compile(
          artboard,
          bucket,
          backdropDemand: demand,
          imageCache: imageCache,
        );
        sceneGenerations++;
      } catch (error) {
        lastError = error;
        _clearEntries();
      }
    }
    if (lastError case final error?) {
      if (exporting) throw error;
      // Explicit preview failure, without substituting the author's material.
      final bounds =
          Offset.zero & Size(artboard.size.width, artboard.size.height);
      canvas.drawRect(
        bounds,
        Paint()..color = Color(artboard.background.value),
      );
      final text = TextPainter(
        text: TextSpan(
          text:
              'No se puede previsualizar el cristal.\n'
              'Reduce el zoom, el tamaño o el desenfoque.',
          style: const TextStyle(
            color: Color(0xffb3261e),
            fontSize: 20,
            backgroundColor: Color(0xfffef7ff),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(1, artboard.size.width - 32));
      text.paint(canvas, const Offset(16, 16));
      text.dispose();
      return;
    }
    canvas.drawPicture(_picture!);
  }

  ui.Picture _compile(
    Artboard artboard,
    double demand, {
    required double backdropDemand,
    required DocumentImageCache? imageCache,
  }) {
    final program = _program;
    if (program == null) throw StateError('Glass shader has not been loaded');
    final bounds =
        Offset.zero & Size(artboard.size.width, artboard.size.height);
    final leaves = _leaves(artboard.nodes).toList();
    final active = {
      for (final node in leaves)
        if (node.glass != null) node.id,
    };
    for (final id in _entries.keys.toList()) {
      if (!active.contains(id)) _entries.remove(id)!.dispose();
    }
    final temporary = <ui.Picture>[];
    var recorder = ui.PictureRecorder();
    var canvas = Canvas(recorder)..clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = Color(artboard.background.value));
    final prefix = <DocumentNode>[];
    try {
      for (final node in leaves) {
        final material = node.glass;
        if (material == null) {
          paintDocumentNode(canvas, node, imageCache: imageCache);
        } else {
          final alpha = switch (node) {
            RectangleNode(:final fill) ||
            ShapeNode(:final fill) => fill.value >> 24,
            TextNode(:final color) => color.value >> 24,
            _ => 255,
          };
          final nodeBounds = node.worldBounds;
          // Reject invisible material before allocating any optical textures.
          // Borders can extend into the artboard even when the fill does not.
          if (alpha == 0 ||
              (node is! TextNode &&
                  !Rect.fromLTWH(
                    nodeBounds.left,
                    nodeBounds.top,
                    nodeBounds.width,
                    nodeBounds.height,
                  ).overlaps(bounds))) {
            _entries.remove(node.id)?.dispose();
            _paintBorders(canvas, node);
            prefix.add(node);
            continue;
          }
          final local = node.movedTo(const Vec2(0, 0));
          final geometry = (_geometryKey(local), exporting ? demand : 2.0);
          final position = Offset(node.position.x, node.position.y);
          var entry = _entries[node.id];
          if (entry == null || entry.geometry != geometry) {
            // Old entries count against admission during replacement.
            final path = _glassPath(local);
            if (path.getBounds().isEmpty ||
                !path.getBounds().shift(position).overlaps(bounds)) {
              _entries.remove(node.id)?.dispose();
              _paintBorders(canvas, node);
              prefix.add(node);
              continue;
            }
            final surface = GlassPathSurface(
              path,
              byteLimit: math.min(
                (exporting ? 16 : 4) * 1024 * 1024,
                math.max(0, byteLimit - bytes),
              ),
              rasterScale: exporting ? demand : 2,
              maximumDimension: exporting ? 4096 : 2048,
            );
            final next = _GlassEntry(geometry, surface, program, exporting);
            entry?.dispose();
            _entries[node.id] = entry = next;
            surfaceGenerations++;
          }
          final worldBounds = entry.surface.path.getBounds().shift(position);
          if (!worldBounds.overlaps(bounds)) {
            _entries.remove(node.id)?.dispose();
            _paintBorders(canvas, node);
            prefix.add(node);
            continue;
          }
          final picture = recorder.endRecording();
          temporary.add(picture);
          final revision = (
            artboard.size,
            artboard.background,
            List<DocumentNode>.unmodifiable(prefix),
          );
          // Structural equality accounts for ephemeral previews whose document
          // revision has not advanced, layer order, group visibility and alpha.
          if (!entry.samePrefix(revision)) {
            entry.backdrop.dispose();
            entry.prefix = revision;
          }
          entry.backdrop.prepare(
            picture,
            entry.prefix!,
            RRect.fromRectAndRadius(worldBounds, Radius.zero),
            material,
            // GlassBackdrop quantizes its input itself. Passing the raw
            // demand avoids rounding an already rounded sqrt(2) power up
            // again (for example 2.0000000000000004 becomes 2.828...). Both
            // caches still resolve the same bucket from the same raw input.
            backdropDemand,
            reservedBytes: bytes - entry.backdrop.bytes,
          );
          recorder = ui.PictureRecorder();
          canvas = Canvas(recorder)
            ..clipRect(bounds)
            ..drawPicture(picture);
          entry.drawing.drawPath(
            canvas,
            entry.surface,
            material,
            entry.backdrop,
            position: position,
            opacity: alpha / 255,
          );
          _paintBorders(canvas, node);
        }
        prefix.add(node);
      }
      return recorder.endRecording();
    } finally {
      if (recorder.isRecording) recorder.endRecording().dispose();
      for (final picture in temporary) {
        picture.dispose();
      }
    }
  }

  void _clearEntries() {
    for (final entry in _entries.values) {
      entry.dispose();
    }
    _entries.clear();
  }

  void dispose() {
    _picture?.dispose();
    _picture = null;
    _artboard = null;
    _clearEntries();
    lastError = null;
  }
}

Object _geometryKey(DocumentNode node) => (
  node.runtimeType,
  node.size,
  node.rotationRadians,
  switch (node) {
    RectangleNode() => node.cornerRadii,
    ShapeNode() => node.kind,
    TextNode() => (node.text, node.fontSize),
    _ => null,
  },
);

Path _glassPath(DocumentNode node) {
  final rect = Rect.fromLTWH(0, 0, node.size.width, node.size.height);
  final path = switch (node) {
    TextNode() => borderCanvasPath(textOutlineFor(node), evenOdd: false),
    RectangleNode() =>
      Path()..addRRect(() {
        final r = node.cornerRadii.clampedTo(node.size);
        return RRect.fromRectAndCorners(
          rect,
          topLeft: Radius.circular(r.topLeft),
          topRight: Radius.circular(r.topRight),
          bottomRight: Radius.circular(r.bottomRight),
          bottomLeft: Radius.circular(r.bottomLeft),
        );
      }()),
    ShapeNode(kind: ShapeKind.ellipse) => Path()..addOval(rect),
    ShapeNode() =>
      Path()..addPolygon([
        for (final point in node.vertices)
          Offset(point.x * rect.width, point.y * rect.height),
      ], true),
    _ => throw StateError('Groups cannot have glass'),
  };
  if (node.rotationRadians == 0) return path;
  final transform = Matrix4.identity()
    ..translateByDouble(rect.center.dx, rect.center.dy, 0, 1)
    ..rotateZ(node.rotationRadians)
    ..translateByDouble(-rect.center.dx, -rect.center.dy, 0, 1);
  return path.transform(transform.storage);
}

void _paintBorders(Canvas canvas, DocumentNode node) {
  canvas.save();
  canvas.translate(node.center.x, node.center.y);
  canvas.rotate(node.rotationRadians);
  canvas.translate(-node.center.x, -node.center.y);
  paintNodeBorder(canvas, node);
  canvas.restore();
}

typedef _Prefix = (Size2, ArgbColor, List<DocumentNode>);

final class _GlassEntry {
  _GlassEntry(
    this.geometry,
    this.surface,
    ui.FragmentProgram program,
    bool exporting,
  ) : drawing = GlassMaterialDrawing(program),
      backdrop = exporting
          ? GlassBackdrop(
              byteLimit: 128 * 1024 * 1024,
              maximumImageBytes: 48 * 1024 * 1024,
              maximumDimension: 8192,
            )
          : GlassBackdrop();
  final Object geometry;
  final GlassPathSurface surface;
  final GlassBackdrop backdrop;
  final GlassMaterialDrawing drawing;
  _Prefix? prefix;
  int get bytes => surface.bytes + backdrop.bytes;
  bool samePrefix(_Prefix next) {
    final old = prefix;
    if (old == null ||
        old.$1 != next.$1 ||
        old.$2 != next.$2 ||
        old.$3.length != next.$3.length) {
      return false;
    }
    for (var i = 0; i < old.$3.length; i++) {
      if (old.$3[i] != next.$3[i]) return false;
    }
    return true;
  }

  void dispose() {
    surface.dispose();
    backdrop.dispose();
    drawing.dispose();
  }
}
