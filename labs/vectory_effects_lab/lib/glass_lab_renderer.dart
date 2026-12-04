import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:vectory/vectory_effects_lab.dart';

enum GlassBackground { colors, text, dark, transparent }

enum GlassShape { card, capsule, circle, text }

RRect glassShape(GlassShape kind) => switch (kind) {
  GlassShape.text => throw ArgumentError("Text uses its glyph path"),
  GlassShape.card => RRect.fromRectAndRadius(
    const Rect.fromLTWH(300, 170, 360, 300),
    const Radius.circular(56),
  ),
  GlassShape.capsule => RRect.fromRectAndRadius(
    const Rect.fromLTWH(220, 270, 520, 100),
    const Radius.circular(50),
  ),
  GlassShape.circle => RRect.fromRectAndRadius(
    const Rect.fromLTWH(340, 180, 280, 280),
    const Radius.circular(140),
  ),
};

/// A single glass object over an explicit, editable vector backdrop. No scene
/// feedback: the captured picture contains only the layers behind the glass.
final class GlassLabRenderer {
  GlassLabRenderer(
    this.program, {
    this.exporting = false,
    this.surfaceScale = 2,
  }) : drawing = GlassMaterialDrawing(program),
       backdrop = exporting
           ? GlassBackdrop(
               byteLimit: 128 * 1024 * 1024,
               maximumImageBytes: 48 * 1024 * 1024,
               maximumDimension: 8192,
             )
           : GlassBackdrop();
  final ui.FragmentProgram program;
  final bool exporting;
  final double surfaceScale;
  final GlassMaterialDrawing drawing;
  final GlassBackdrop backdrop;
  ui.Picture? _content;
  GlassBackground? _background;
  GlassPathSurface? _surface;
  String? _text;
  int surfaceGenerations = 0;
  int get surfaceBytes => _surface?.bytes ?? 0;
  Path textPath(String text) {
    final node = TextNode(
      id: 'glass-text',
      name: 'Cristal',
      position: const Vec2(0, 0),
      size: const Size2(10000, 1000),
      text: text,
      color: const ArgbColor(0xffffffff),
      fontSize: 180,
    );
    final path = borderCanvasPath(textOutlineFor(node), evenOdd: false);
    final natural = path.getBounds();
    if (natural.isEmpty) {
      throw ArgumentError(
        'El texto no contiene letras visibles en Inter Bold.',
      );
    }
    final fit = math.min(
      1.0,
      math.min(760 / natural.width, 220 / natural.height),
    );
    final transform = Matrix4.identity()
      ..translateByDouble(480, 320, 0, 1)
      ..scaleByDouble(fit, fit, fit, 1)
      ..translateByDouble(-natural.center.dx, -natural.center.dy, 0, 1);
    return path.transform(transform.storage);
  }

  GlassPathSurface surface(String text) {
    if (_surface != null && _text == text) return _surface!;
    final next = GlassPathSurface(
      textPath(text),
      rasterScale: surfaceScale,
      maximumDimension: exporting ? 4096 : 2048,
      byteLimit: math.min(
        (exporting ? 16 : 4) * 1024 * 1024,
        backdrop.byteLimit - backdrop.bytes - surfaceBytes,
      ),
    );
    _surface?.dispose();
    _surface = next;
    _text = text;
    surfaceGenerations++;
    return next;
  }

  Rect objectBounds(GlassShape shape, String text) => shape == GlassShape.text
      ? surface(text).path.getBounds()
      : glassShape(shape).outerRect;
  bool hitTest(GlassShape shape, String text, Offset position, Offset point) =>
      shape == GlassShape.text
      ? surface(text).path.contains(point - position)
      : glassShape(shape).contains(point - position);
  int lastCpuUs = 0;
  Object? lastError;
  ui.Picture content(GlassBackground kind) {
    if (_content != null && _background == kind) return _content!;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const board = Rect.fromLTWH(0, 0, 960, 640);
    canvas.clipRect(board);
    if (kind != GlassBackground.transparent) {
      canvas.drawRect(
        board,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff765df0), Color(0xfff394b4), Color(0xfff8bf74)],
          ).createShader(board),
      );
      if (kind == GlassBackground.dark) {
        canvas.drawColor(const Color(0xb8000015), BlendMode.srcOver);
      }
      for (var i = 0; i < 8; i++) {
        canvas.drawOval(
          Rect.fromLTWH(
            -130 + i * 135.0,
            80 + math.sin(i * .8) * 140,
            300,
            410,
          ),
          Paint()..color = Color(i.isEven ? 0x44334cf5 : 0x4484f8db),
        );
      }
    }
    final text = TextPainter(
      text: TextSpan(
        text: kind == GlassBackground.text
            ? 'VECTOR  VECTOR  VECTOR\nVECTOR  VECTOR  VECTOR\nVECTOR  VECTOR  VECTOR\nVECTOR  VECTOR  VECTOR'
            : 'Vectory\nLiquid glass',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: kind == GlassBackground.text ? 52 : 100,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: kind == GlassBackground.dark
              ? const Color(0xccffffff)
              : const Color(0xaa241744),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 940);
    text.paint(canvas, const Offset(30, 120));
    text.dispose();
    if (kind != GlassBackground.text) {
      for (var x = 60; x < 960; x += 60) {
        canvas.drawLine(
          Offset(x.toDouble(), 0),
          Offset(x.toDouble(), 640),
          Paint()
            ..color = const Color(0x35ffffff)
            ..strokeWidth = 2,
        );
      }
    }
    _content?.dispose();
    _background = kind;
    return _content = recorder.endRecording();
  }

  void paint(
    Canvas canvas, {
    required GlassMaterial material,
    GlassBackground background = GlassBackground.colors,
    GlassShape shape = GlassShape.card,
    String text = 'GLASS',
    Offset position = Offset.zero,
    double scale = 1,
    bool enabled = true,
    double movement = 0,
    Offset light = const Offset(-.5, -.866),
    bool strict = false,
  }) {
    final watch = Stopwatch()..start();
    final picture = content(background);
    final shift = Offset(math.sin(movement) * 18, (math.cos(movement) - 1) * 8);

    canvas.save();
    try {
      canvas.clipRect(const Rect.fromLTWH(0, 0, 960, 640));
      canvas.save();
      canvas.translate(shift.dx, shift.dy);
      canvas.drawPicture(picture);
      canvas.restore();
      lastError = null;
      if (enabled) {
        try {
          final pathSurface = shape == GlassShape.text ? surface(text) : null;
          final form = pathSurface == null
              ? glassShape(shape).shift(position)
              : RRect.fromRectAndRadius(
                  pathSurface.path.getBounds().shift(position),
                  Radius.zero,
                );
          final sampleShape = form.shift(-shift);
          backdrop.prepare(
            picture,
            background,
            sampleShape,
            material,
            scale,
            reservedBytes: surfaceBytes,
          );
          // Shadow is excluded from the sampled prefix for both paths and shapes.
          if (material.reflection > 0) {
            final shadow = Paint()
              ..color = Color.fromARGB(
                (material.reflection * 30).round(),
                0,
                0,
                0,
              )
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
            if (pathSurface == null) {
              canvas.drawRRect(form.shift(const Offset(0, 9)), shadow);
            } else {
              canvas.save();
              try {
                canvas.translate(position.dx, position.dy + 9);
                canvas.drawPath(pathSurface.path, shadow);
              } finally {
                canvas.restore();
              }
            }
          }
          if (pathSurface != null) {
            drawing.drawPath(
              canvas,
              pathSurface,
              material,
              backdrop,
              light: light,
              position: position,
              backdropShift: shift,
            );
          } else {
            canvas.save();
            try {
              canvas.translate(shift.dx, shift.dy);
              drawing.draw(
                canvas,
                sampleShape,
                material,
                backdrop,
                light: light,
              );
            } finally {
              canvas.restore();
            }
          }
        } catch (error) {
          lastError = error;
          if (strict) rethrow;
          // Keep the reference background visible and report admission/failure in
          // the host; never replace the requested glass with a different material.
        }
      }
    } finally {
      canvas.restore();
      watch.stop();
      lastCpuUs = watch.elapsedMicroseconds;
    }
  }

  void dispose() {
    backdrop.dispose();
    drawing.dispose();
    _surface?.dispose();
    _surface = null;
    _text = null;
    _content?.dispose();
    _content = null;
  }
}
