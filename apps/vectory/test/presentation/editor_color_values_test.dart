import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/presentation/editor_color_values.dart';

void main() {
  const current = Color(0x80123456);
  test('HEX, RGB and HSL keep alpha; ARGB can replace it explicitly', () {
    Color? parse(String value, EditorColorFormat format) =>
        EditorColorValues.parse(value, format, current);
    expect(parse('#abc', EditorColorFormat.hex)!.toARGB32(), 0x80aabbcc);
    expect(parse('FFFFFF', EditorColorFormat.hex)!.toARGB32(), 0x80ffffff);
    expect(parse('00112233', EditorColorFormat.hex)!.toARGB32(), 0x00112233);
    expect(parse('255, 0, 128', EditorColorFormat.rgb)!.toARGB32(), 0x80ff0080);
    expect(
      parse('180°, 100%, 50%', EditorColorFormat.hsl)!.toARGB32(),
      0x8000ffff,
    );
    expect(
      parse('360, 100, 50', EditorColorFormat.hsl)!.toARGB32(),
      0x80ff0000,
    );
  });
  test('invalid input never becomes a clamped or partially parsed color', () {
    for (final format in EditorColorFormat.values) {
      for (final source in [
        '',
        '#',
        'no color',
        'NaN, 50, 50',
        'Infinity, 1, 1',
        '1, 2, 3, 4',
      ]) {
        expect(EditorColorValues.parse(source, format, current), isNull);
      }
    }
    for (final source in [
      '1234',
      'FFFFFFFFF',
      '-123456',
      '0x123456',
      '#gg0000',
    ]) {
      expect(
        EditorColorValues.parse(source, EditorColorFormat.hex, current),
        isNull,
      );
    }
    for (final source in ['256, 0, 0', '-1, 0, 0', '1.5, 0, 0', '100%, 0, 0']) {
      expect(
        EditorColorValues.parse(source, EditorColorFormat.rgb, current),
        isNull,
      );
    }
    for (final source in [
      '361, 100, 50',
      '-1, 100, 50',
      '10, 101, 50',
      '10, 50, -1',
    ]) {
      expect(
        EditorColorValues.parse(source, EditorColorFormat.hsl, current),
        isNull,
      );
    }
  });
}
