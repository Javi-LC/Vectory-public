import 'package:flutter/material.dart';

import '../core/model/vectory_document.dart';
import '../rendering/fill_gradient.dart';
import 'editor_shell_style.dart';

final class EditorColorSwatch extends StatelessWidget {
  const EditorColorSwatch({
    super.key,
    required this.color,
    this.gradient,
    this.texture,
    this.textureLayers = const [],
    this.extent = 24,
  });
  final FillGradient? gradient;
  final ImageTexture? texture;
  final List<ImageTextureLayer> textureLayers;
  final Color color;
  final double extent;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: textureLayers.isNotEmpty
        ? SizedBox.square(
            dimension: extent,
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final layer in textureLayers)
                  Opacity(
                    opacity: layer.opacity,
                    child: Image.memory(
                      layer.texture.bytes,
                      cacheWidth: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined, size: 16),
                    ),
                  ),
              ],
            ),
          )
        : switch (texture) {
            final image? => Image.memory(
              image.bytes,
              width: extent,
              height: extent,
              cacheWidth: 64,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => SizedBox.square(
                dimension: extent,
                child: const Icon(Icons.broken_image_outlined, size: 16),
              ),
            ),
            null => CustomPaint(
              size: Size.square(extent),
              painter: _SwatchPainter(
                color,
                gradient,
                EditorShellStyle.colorsOf(context).muted,
                EditorShellStyle.colorsOf(context).panel,
              ),
            ),
          },
  );
}

final class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.color, this.gradient, this.light, this.dark);
  final FillGradient? gradient;
  final Color color;
  final Color light;
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 4; x++) {
        paint.color = (x + y).isEven ? light : dark;
        canvas.drawRect(
          Rect.fromLTWH(
            x * size.width / 4,
            y * size.height / 4,
            size.width / 4,
            size.height / 4,
          ),
          paint,
        );
      }
    }
    canvas.drawRect(
      Offset.zero & size,
      paint
        ..color = gradient == null
            ? color
            : Colors.white.withValues(alpha: color.a)
        ..shader = gradient == null
            ? null
            : flutterFillGradient(gradient!).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_SwatchPainter oldDelegate) =>
      gradient != oldDelegate.gradient ||
      color != oldDelegate.color ||
      light != oldDelegate.light ||
      dark != oldDelegate.dark;
}
