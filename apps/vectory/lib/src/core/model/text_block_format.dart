enum TextBlockAlignment { left, center, right, justify }

enum TextBlockVerticalAlignment { top, middle, bottom }

enum TextBlockOverflow { clip, visible }

enum TextBlockList { none, bullets, numbers }

enum TextBlockDecoration { solid, doubleLine, dotted, dashed, wavy }

enum TextBlockScript { normal, superscript, subscript }

/// Paragraph layout and typography in document units. A missing format keeps
/// the appearance of legacy single-line text.
final class TextBlockFormat {
  const TextBlockFormat({
    this.alignment = TextBlockAlignment.left,
    this.verticalAlignment = TextBlockVerticalAlignment.top,
    this.overflow = TextBlockOverflow.clip,
    this.list = TextBlockList.none,
    this.weight = 700,
    this.italic = false,
    this.lineHeight = 1.2,
    this.tracking = 0,
    this.padding = 0,
    this.indent = 0,
    this.paragraphSpacing = 0,
    this.underline = false,
    this.strikeThrough = false,
    this.kerning = true,
    this.ligatures = true,
    this.tabularNumbers = false,
    this.stylisticAlternates = false,
    this.decoration = TextBlockDecoration.solid,
    this.decorationThickness = 1,
    this.script = TextBlockScript.normal,
    this.opticalSize = 14,
  });

  final TextBlockAlignment alignment;
  final TextBlockVerticalAlignment verticalAlignment;
  final TextBlockOverflow overflow;
  final TextBlockList list;
  final int weight;
  final bool italic;
  final double lineHeight;
  final double tracking;
  final double padding;
  final double indent;
  final double paragraphSpacing;
  final bool underline;
  final bool strikeThrough;
  final bool kerning;
  final bool ligatures;
  final bool tabularNumbers;
  final bool stylisticAlternates;
  final TextBlockDecoration decoration;
  final double decorationThickness;
  final TextBlockScript script;
  final double opticalSize;

  bool get isValid =>
      weight >= 100 &&
      weight <= 900 &&
      lineHeight.isFinite &&
      lineHeight >= .5 &&
      lineHeight <= 5 &&
      tracking.isFinite &&
      tracking.abs() <= 100 &&
      padding.isFinite &&
      padding >= 0 &&
      padding <= 10000 &&
      indent.isFinite &&
      indent >= 0 &&
      indent <= 10000 &&
      paragraphSpacing.isFinite &&
      paragraphSpacing >= 0 &&
      paragraphSpacing <= 10000 &&
      decorationThickness.isFinite &&
      decorationThickness >= .1 &&
      decorationThickness <= 10 &&
      opticalSize.isFinite &&
      opticalSize >= 14 &&
      opticalSize <= 32;

  TextBlockFormat copyWith({
    TextBlockAlignment? alignment,
    TextBlockVerticalAlignment? verticalAlignment,
    TextBlockOverflow? overflow,
    TextBlockList? list,
    int? weight,
    bool? italic,
    double? lineHeight,
    double? tracking,
    double? padding,
    double? indent,
    double? paragraphSpacing,
    bool? underline,
    bool? strikeThrough,
    bool? kerning,
    bool? ligatures,
    bool? tabularNumbers,
    bool? stylisticAlternates,
    TextBlockDecoration? decoration,
    double? decorationThickness,
    TextBlockScript? script,
    double? opticalSize,
  }) => TextBlockFormat(
    alignment: alignment ?? this.alignment,
    verticalAlignment: verticalAlignment ?? this.verticalAlignment,
    overflow: overflow ?? this.overflow,
    list: list ?? this.list,
    weight: weight ?? this.weight,
    italic: italic ?? this.italic,
    lineHeight: lineHeight ?? this.lineHeight,
    tracking: tracking ?? this.tracking,
    padding: padding ?? this.padding,
    indent: indent ?? this.indent,
    paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    underline: underline ?? this.underline,
    strikeThrough: strikeThrough ?? this.strikeThrough,
    kerning: kerning ?? this.kerning,
    ligatures: ligatures ?? this.ligatures,
    tabularNumbers: tabularNumbers ?? this.tabularNumbers,
    stylisticAlternates: stylisticAlternates ?? this.stylisticAlternates,
    decoration: decoration ?? this.decoration,
    decorationThickness: decorationThickness ?? this.decorationThickness,
    script: script ?? this.script,
    opticalSize: opticalSize ?? this.opticalSize,
  );

  @override
  bool operator ==(Object other) =>
      other is TextBlockFormat &&
      other.alignment == alignment &&
      other.verticalAlignment == verticalAlignment &&
      other.overflow == overflow &&
      other.list == list &&
      other.weight == weight &&
      other.italic == italic &&
      other.lineHeight == lineHeight &&
      other.tracking == tracking &&
      other.padding == padding &&
      other.indent == indent &&
      other.paragraphSpacing == paragraphSpacing &&
      other.underline == underline &&
      other.strikeThrough == strikeThrough &&
      other.kerning == kerning &&
      other.ligatures == ligatures &&
      other.tabularNumbers == tabularNumbers &&
      other.stylisticAlternates == stylisticAlternates &&
      other.decoration == decoration &&
      other.decorationThickness == decorationThickness &&
      other.script == script &&
      other.opticalSize == opticalSize;

  @override
  int get hashCode => Object.hash(
    alignment,
    verticalAlignment,
    overflow,
    list,
    weight,
    italic,
    lineHeight,
    tracking,
    padding,
    indent,
    paragraphSpacing,
    underline,
    strikeThrough,
    kerning,
    ligatures,
    Object.hash(
      tabularNumbers,
      stylisticAlternates,
      decoration,
      decorationThickness,
      script,
      opticalSize,
    ),
  );
}
