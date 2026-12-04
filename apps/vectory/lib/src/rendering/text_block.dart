import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../core/model/vectory_document.dart';

void paintFormattedText(
  Canvas canvas,
  TextNode node,
  Rect bounds,
  Paint paint,
) {
  final format = node.format!;
  final inner = Rect.fromLTWH(
    bounds.left + format.padding,
    bounds.top + format.padding,
    math.max(0.0, bounds.width - 2 * format.padding),
    math.max(0.0, bounds.height - 2 * format.padding),
  );
  if (inner.width <= 0 ||
      (inner.height <= 0 && format.overflow == TextBlockOverflow.clip)) {
    return;
  }
  final style = TextStyle(
    fontFamily: 'Inter',
    foreground: paint,
    fontSize: node.fontSize,
    fontWeight: FontWeight(format.weight),
    fontStyle: format.italic ? FontStyle.italic : FontStyle.normal,
    height: format.lineHeight,
    letterSpacing: format.tracking,
    decoration: TextDecoration.combine([
      if (format.underline) TextDecoration.underline,
      if (format.strikeThrough) TextDecoration.lineThrough,
    ]),
    decorationColor: Color(node.color.value),
    decorationThickness: format.decorationThickness,
    decorationStyle: switch (format.decoration) {
      TextBlockDecoration.solid => TextDecorationStyle.solid,
      TextBlockDecoration.doubleLine => TextDecorationStyle.double,
      TextBlockDecoration.dotted => TextDecorationStyle.dotted,
      TextBlockDecoration.dashed => TextDecorationStyle.dashed,
      TextBlockDecoration.wavy => TextDecorationStyle.wavy,
    },
    fontVariations: [
      FontVariation.weight(format.weight.toDouble()),
      FontVariation.opticalSize(format.opticalSize),
    ],
    fontFeatures: [
      FontFeature('kern', format.kerning ? 1 : 0),
      FontFeature('liga', format.ligatures ? 1 : 0),
      if (format.tabularNumbers) const FontFeature.tabularFigures(),
      if (format.stylisticAlternates) const FontFeature('salt'),
      if (format.script == TextBlockScript.superscript)
        const FontFeature('sups'),
      if (format.script == TextBlockScript.subscript) const FontFeature('subs'),
    ],
  );
  final alignment = switch (format.alignment) {
    TextBlockAlignment.left => TextAlign.left,
    TextBlockAlignment.center => TextAlign.center,
    TextBlockAlignment.right => TextAlign.right,
    TextBlockAlignment.justify => TextAlign.justify,
  };
  final paragraphs = <({TextPainter painter, double y})>[];
  final indent = math.min(format.indent, math.max(0.0, inner.width - 1));
  final width = inner.width - indent;
  var totalHeight = 0.0;
  var number = 0;
  // Scan over the original string so clipping does not have to allocate
  // paragraph substrings that fall outside the box.
  var start = 0;
  try {
    while (start <= node.text.length) {
      if (number > 0) totalHeight += format.paragraphSpacing;
      if (format.overflow == TextBlockOverflow.clip &&
          totalHeight >= inner.height) {
        break;
      }
      final newline = node.text.indexOf('\n', start);
      final end = newline == -1 ? node.text.length : newline;
      final paragraph = node.text.substring(start, end);
      number++;
      final prefix = switch (format.list) {
        TextBlockList.none => '',
        TextBlockList.bullets => '•  ',
        TextBlockList.numbers => '$number.  ',
      };
      final painter = TextPainter(
        text: TextSpan(
          text: paragraph.isEmpty && prefix.isEmpty
              ? '\u200B'
              : '$prefix$paragraph',
          style: style,
        ),
        textDirection: TextDirection.ltr,
        textAlign: alignment,
        textWidthBasis: TextWidthBasis.parent,
        maxLines: format.overflow == TextBlockOverflow.clip
            ? ((inner.height - totalHeight) /
                          (node.fontSize * format.lineHeight))
                      .clamp(1, node.text.length + 1)
                      .ceil() +
                  1
            : null,
      );
      paragraphs.add((painter: painter, y: totalHeight));
      painter.layout(minWidth: width, maxWidth: width);
      totalHeight += painter.height;
      start = end + 1;
    }
    final available = math.max(0.0, inner.height - totalHeight);
    final verticalOffset = switch (format.verticalAlignment) {
      TextBlockVerticalAlignment.top => 0.0,
      TextBlockVerticalAlignment.middle => available / 2,
      TextBlockVerticalAlignment.bottom => available,
    };
    canvas.save();
    try {
      if (format.overflow == TextBlockOverflow.clip) canvas.clipRect(inner);
      for (final entry in paragraphs) {
        entry.painter.paint(
          canvas,
          inner.topLeft + Offset(indent, verticalOffset + entry.y),
        );
      }
    } finally {
      canvas.restore();
    }
  } finally {
    for (final entry in paragraphs) {
      entry.painter.dispose();
    }
  }
}
