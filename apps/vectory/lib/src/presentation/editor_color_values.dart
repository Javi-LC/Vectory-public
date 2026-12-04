import 'package:flutter/painting.dart';

enum EditorColorFormat { hex, rgb, hsl }

/// Presentation-only conversions. The document still stores an exact ARGB int.
abstract final class EditorColorValues {
  static String format(
    Color color,
    EditorColorFormat format,
  ) => switch (format) {
    EditorColorFormat.hex =>
      (color.toARGB32() & 0xffffff)
          .toRadixString(16)
          .padLeft(6, '0')
          .toUpperCase(),
    EditorColorFormat.rgb =>
      '${(color.r * 255).round()}, ${(color.g * 255).round()}, ${(color.b * 255).round()}',
    EditorColorFormat.hsl => _hsl(color),
  };

  static String _hsl(Color color) {
    final hsl = HSLColor.fromColor(color);
    return '${hsl.hue.round()}°, ${(hsl.saturation * 100).round()}%, '
        '${(hsl.lightness * 100).round()}%';
  }

  /// Six-digit HEX, RGB and HSL keep the separately edited alpha. Eight-digit
  /// HEX uses AARRGGBB, matching the existing inspector and document codec.
  /// Reject malformed/out-of-range input rather than silently clamping it.
  static Color? parse(String source, EditorColorFormat format, Color current) {
    final text = source.trim();
    if (format == EditorColorFormat.hex) {
      var hex = text.startsWith('#') ? text.substring(1) : text;
      if (!RegExp(r'^(?:[\da-fA-F]{3}|[\da-fA-F]{6}|[\da-fA-F]{8})$')
          .hasMatch(hex)) {
        return null;
      }
      if (hex.length == 3) {
        hex = hex.split('').map((digit) => '$digit$digit').join();
      }
      final value = int.parse(hex, radix: 16);
      return hex.length == 8
          ? Color(value)
          : Color(0xff000000 | value).withValues(alpha: current.a);
    }
    final parts = text.split(',');
    if (parts.length != 3) return null;
    final values = <double>[];
    for (var i = 0; i < parts.length; i++) {
      final raw = parts[i].trim();
      final number = format == EditorColorFormat.hsl
          ? raw.replaceFirst(i == 0 ? RegExp(r'°$') : RegExp(r'%$'), '').trim()
          : raw;
      final value = double.tryParse(number);
      if (value == null || !value.isFinite) return null;
      values.add(value);
    }
    if (format == EditorColorFormat.rgb) {
      if (values.any(
        (value) => value < 0 || value > 255 || value != value.roundToDouble(),
      )) {
        return null;
      }
      return Color.fromARGB(
        (current.a * 255).round(),
        values[0].toInt(),
        values[1].toInt(),
        values[2].toInt(),
      );
    }
    if (values[0] < 0 ||
        values[0] > 360 ||
        values[1] < 0 ||
        values[1] > 100 ||
        values[2] < 0 ||
        values[2] > 100) {
      return null;
    }
    return HSLColor.fromAHSL(
      current.a,
      values[0] % 360,
      values[1] / 100,
      values[2] / 100,
    ).toColor();
  }
}
