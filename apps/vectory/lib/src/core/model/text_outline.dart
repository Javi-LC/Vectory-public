import 'dart:collection';
import 'dart:typed_data';

import 'package:glyph_path/glyph_path.dart' as glyph;

import 'border_geometry.dart';
import 'vectory_document.dart';

glyph.Font? _font;
final _outlines = LinkedHashMap<TextNode, BorderVectorPath>.identity();
int _retainedCommands = 0;
bool get textOutlineFontReady => _font != null;

/// The platform adapter loads the licensed static Inter 700 asset once.
void initializeTextOutlineFont(Uint8List bytes) {
  _font = glyph.Font.parse(
    bytes,
    maxGlyphCacheSize: 256,
    maxShapeCacheSize: 64,
  );
  _outlines.clear();
  _retainedCommands = 0;
}

bool hasGlyphBorders(TextNode node) =>
    bordersOf(node)
        .any((border) => border.textTarget == TextBorderTarget.glyphs);

/// Single-line Inter outlines. The fill and every glyph border use this same
/// layout, including kerning, ligatures, composite accents and counters.
BorderVectorPath textOutlineFor(TextNode node) {
  final font = _font;
  if (font == null) throw StateError('Text outline font has not been loaded');
  final cached = _outlines.remove(node);
  if (cached != null) {
    _outlines[node] = cached;
    return cached;
  }
  final commands = <BorderPathCommand>[];
  final baseline =
      node.position.y +
      node.fontSize * font.ascender / (font.ascender - font.descender);
  final source = node.text.split('\n').first;
  var offset = 0.0, index = 0;
  // Bounded parser calls also handle documents containing very long lines.
  while (index < source.length && offset < node.size.width) {
    var end = (index + 512).clamp(0, source.length);
    if (end < source.length &&
        source.codeUnitAt(end - 1) >= 0xd800 &&
        source.codeUnitAt(end - 1) <= 0xdbff) {
      end--;
    }
    final chunk = source.substring(index, end);
    final result = font.generateGlyphPaths(chunk, fontSize: 1);
    for (final item in result.glyphs) {
      if (offset + item.positionX * node.fontSize > 0 &&
          offset + (item.positionX + item.advanceWidth) * node.fontSize >
              node.size.width + .001) {
        index = source.length;
        break;
      }
      Vec2 point(double x, double y) => Vec2(
        node.position.x + offset + (item.positionX + x) * node.fontSize,
        baseline - y * node.fontSize,
      );
      for (final command in item.commands) {
        commands.add(switch (command) {
          glyph.MoveTo() => BorderMove(point(command.x, command.y)),
          glyph.LineTo() => BorderLine(point(command.x, command.y)),
          glyph.QuadTo() => BorderQuadratic(
            point(command.controlX, command.controlY),
            point(command.x, command.y),
          ),
          glyph.CubicTo() => BorderCubic(
            point(command.control1X, command.control1Y),
            point(command.control2X, command.control2Y),
            point(command.x, command.y),
          ),
          glyph.ClosePath() => const BorderClose(),
        });
      }
    }
    if (result.glyphs.isNotEmpty) {
      final last = result.glyphs.last;
      offset += (last.positionX + last.advanceWidth) * node.fontSize;
    }
    if (index < source.length) index = end;
  }
  final outline = BorderVectorPath(commands);
  if (commands.length <= 32768) {
    _outlines[node] = outline;
    _retainedCommands += commands.length;
    while (_outlines.length > 128 || _retainedCommands > 32768) {
      _retainedCommands -= _outlines
          .remove(_outlines.keys.first)!
          .commands
          .length;
    }
  }
  return outline;
}
