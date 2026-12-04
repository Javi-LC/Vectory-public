import 'dart:math' as math;

import 'package:clipper2/clipper2.dart' as clipper;

import 'vectory_document.dart';
import 'text_outline.dart';

/// Vector commands shared by the viewport/PNG adapter and the SVG encoder.
sealed class BorderPathCommand {
  const BorderPathCommand();
}

final class BorderMove extends BorderPathCommand {
  const BorderMove(this.point);
  final Vec2 point;
}

final class BorderLine extends BorderPathCommand {
  const BorderLine(this.point);
  final Vec2 point;
}

final class BorderArc extends BorderPathCommand {
  const BorderArc(this.center, this.radius, this.start, this.sweep);
  final Vec2 center;
  final Vec2 radius;
  final double start;
  final double sweep;
  Vec2 at(double angle) => Vec2(
    center.x + math.cos(angle) * radius.x,
    center.y + math.sin(angle) * radius.y,
  );
}

final class BorderQuadratic extends BorderPathCommand {
  const BorderQuadratic(this.control, this.point);
  final Vec2 control, point;
}

final class BorderCubic extends BorderPathCommand {
  const BorderCubic(this.first, this.second, this.point);
  final Vec2 first, second, point;
}

final class BorderClose extends BorderPathCommand {
  const BorderClose();
}

final class BorderVectorPath {
  BorderVectorPath(Iterable<BorderPathCommand> commands)
    : commands = List.unmodifiable(commands);
  final List<BorderPathCommand> commands;
  bool get closed => commands.isNotEmpty && commands.last is BorderClose;
  Iterable<BorderVectorPath> get contours sync* {
    var current = <BorderPathCommand>[];
    for (final c in commands) {
      if (c is BorderMove && current.isNotEmpty) {
        yield BorderVectorPath(current);
        current = [];
      }
      current.add(c);
    }
    if (current.isNotEmpty) yield BorderVectorPath(current);
  }

  String get svgData {
    final result = StringBuffer();
    for (final command in commands) {
      switch (command) {
        case BorderMove(:final point):
          result.write('M ${_n(point.x)} ${_n(point.y)} ');
        case BorderLine(:final point):
          result.write('L ${_n(point.x)} ${_n(point.y)} ');
        case BorderQuadratic(:final control, :final point):
          result.write(
            'Q ${_n(control.x)} ${_n(control.y)} ${_n(point.x)} ${_n(point.y)} ',
          );
        case BorderCubic(:final first, :final second, :final point):
          result.write(
            'C ${_n(first.x)} ${_n(first.y)} ${_n(second.x)} ${_n(second.y)} ${_n(point.x)} ${_n(point.y)} ',
          );
        case BorderArc(:final radius, :final start, :final sweep):
          final end = command.at(start + sweep);
          result.write(
            'A ${_n(radius.x)} ${_n(radius.y)} 0 ${sweep.abs() > math.pi ? '1' : '0'} ${sweep >= 0 ? '1' : '0'} ${_n(end.x)} ${_n(end.y)} ',
          );
        case BorderClose():
          result.write('Z ');
      }
    }
    return result.toString().trimRight();
  }

  late final List<_MetricPiece> _pieces = _buildPieces();
  double get estimatedLength => _pieces.fold(0, (sum, p) => sum + p.length);
  List<Vec2> pointsAtInterval(double interval, {double phase = 0}) {
    final result = <Vec2>[];
    var next = phase;
    for (final p in _pieces) {
      if (p.length <= 1e-12) continue;
      while (next < p.length && result.length < 4096) {
        result.add(p.at(next / p.length));
        next += interval;
      }
      next = math.max(0, next - p.length);
    }
    return List.unmodifiable(result);
  }

  BorderVectorPath extract(double from, double to) {
    final result = <BorderPathCommand>[];
    var distance = 0.0;
    for (final p in _pieces) {
      final end = distance + p.length;
      if (p.length > 1e-12 && end > from && distance < to) {
        final a = ((from - distance) / p.length).clamp(0.0, 1.0);
        final b = ((to - distance) / p.length).clamp(0.0, 1.0);
        if (result.isEmpty) result.add(BorderMove(p.at(a)));
        final command = p.command(a, b);
        final previous = result.isEmpty ? null : result.last;
        if (command is BorderArc &&
            previous is BorderArc &&
            command.center == previous.center &&
            command.radius == previous.radius &&
            (command.start - previous.start - previous.sweep).abs() < 1e-9) {
          result[result.length - 1] = BorderArc(
            previous.center,
            previous.radius,
            previous.start,
            previous.sweep + command.sweep,
          );
        } else {
          result.add(command);
        }
      }
      distance = end;
      if (distance >= to) break;
    }
    return BorderVectorPath(result);
  }

  /// Offset/boolean input remains vectors, with curve deviation bounded to
  /// 0.005 document units; original fill curves are retained verbatim.
  List<List<Vec2>> get flattenedContours => [
    for (final contour in contours)
      [
        if (contour._pieces.isNotEmpty) contour._pieces.first.from,
        for (final p in contour._pieces) p.to,
      ],
  ];

  List<_MetricPiece> _buildPieces() {
    final result = <_MetricPiece>[];
    Vec2? cursor, origin;
    void line(Vec2 a, Vec2 b) => result.add(_MetricPiece.line(a, b));
    void curve(List<Vec2> points, int depth) {
      final a = points.first, b = points.last;
      final length = _distance(a, b);
      double error(Vec2 p) => length < 1e-10
          ? _distance(a, p)
          : ((b.x - a.x) * (a.y - p.y) - (a.x - p.x) * (b.y - a.y)).abs() /
                length;
      if (depth >= 12 ||
          points
              .skip(1)
              .take(points.length - 2)
              .every((p) => error(p) <= .005)) {
        line(a, b);
        return;
      }
      final left = <Vec2>[a], right = <Vec2>[b];
      var level = points;
      while (level.length > 1) {
        level = [
          for (var i = 0; i < level.length - 1; i++)
            _mix(level[i], level[i + 1], .5),
        ];
        left.add(level.first);
        right.add(level.last);
      }
      curve(left, depth + 1);
      curve(right.reversed.toList(), depth + 1);
    }

    for (final c in commands) {
      switch (c) {
        case BorderMove(:final point):
          cursor = origin = point;
        case BorderLine(:final point):
          if (cursor != null) line(cursor, point);
          cursor = point;
        case BorderQuadratic(:final control, :final point):
          if (cursor != null) curve([cursor, control, point], 0);
          cursor = point;
        case BorderCubic(:final first, :final second, :final point):
          if (cursor != null) curve([cursor, first, second, point], 0);
          cursor = point;
        case BorderArc(:final start, :final sweep):
          final count =
              (sweep.abs() * math.sqrt(math.max(c.radius.x, c.radius.y) / .04))
                  .ceil()
                  .clamp(4, 2048);
          for (var i = 0; i < count; i++) {
            final a = start + sweep * i / count,
                b = start + sweep * (i + 1) / count;
            result.add(_MetricPiece.arc(c, a, b));
          }
          cursor = c.at(start + sweep);
        case BorderClose():
          if (cursor != null && origin != null) line(cursor, origin);
          cursor = origin;
      }
    }
    return result;
  }
}

double _distance(Vec2 a, Vec2 b) =>
    math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));
Vec2 _mix(Vec2 a, Vec2 b, double t) =>
    Vec2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);

final class _MetricPiece {
  _MetricPiece.line(this.from, this.to) : arc = null, a = 0, b = 0;
  _MetricPiece.arc(BorderArc curve, this.a, this.b)
    : arc = curve,
      from = curve.at(a),
      to = curve.at(b);
  final Vec2 from, to;
  final BorderArc? arc;
  final double a, b;
  double get length => _distance(from, to);
  Vec2 at(double t) => arc?.at(a + (b - a) * t) ?? _mix(from, to, t);
  BorderPathCommand command(double start, double end) => arc == null
      ? BorderLine(at(end))
      : BorderArc(
          arc!.center,
          arc!.radius,
          a + (b - a) * start,
          (b - a) * (end - start),
        );
}

final class BorderStrokeGeometry {
  BorderStrokeGeometry({
    required this.path,
    required this.width,
    required double nominalWidth,
    required BorderLineStyle style,
    NodeBorder? border,
    this.clip,
    int maximumRepeats = 4096,
  }) {
    final settings = border ?? NodeBorder(style: style);
    cap = settings.cap;
    final length = path.estimatedLength;
    final nominal =
        nominalWidth *
        (style == BorderLineStyle.dotted
            ? 2
            : settings.dashLength + settings.gapLength) /
        settings.density;
    final count = (length / math.max(nominal, 1e-12)).round().clamp(
      1,
      maximumRepeats,
    );
    final period = length > 0
        ? length / count
        : math.max(nominal, length / maximumRepeats);
    final fraction =
        settings.dashLength / (settings.dashLength + settings.gapLength);
    dash = style == BorderLineStyle.dotted ? 0 : period * fraction;
    gap = style == BorderLineStyle.dotted ? period : period * (1 - fraction);
    dots = style == BorderLineStyle.dotted && length > 0
        ? path.pointsAtInterval(period, phase: path.closed ? 0 : period / 2)
        : const [];
    dashes = style == BorderLineStyle.dashed && length > 0
        ? [
            for (var i = 0; i < count; i++)
              if (i * period + gap / 2 < length)
                path.extract(
                  i * period + gap / 2,
                  math.min(length, i * period + gap / 2 + dash),
                ),
          ]
        : const [];
  }
  final BorderVectorPath path;
  final BorderVectorPath? clip;
  final double width;
  late final double dash, gap;
  late final BorderCap cap;
  late final List<Vec2> dots;
  late final List<BorderVectorPath> dashes;
}

final class BorderGeometry {
  const BorderGeometry({this.fill, this.clip, this.strokes = const []});
  final BorderVectorPath? fill;

  /// Even-odd path. Strokes are intersected with this and their side clip.
  final BorderVectorPath? clip;
  final List<BorderStrokeGeometry> strokes;
}

/// Tests the visible border stack, including its line pattern and clipping.
/// Fill hit-testing remains owned by each document node.
bool borderContainsNode(DocumentNode node, Vec2 point) {
  for (final layer in nodeBorderGeometries(node)) {
    final border = layer.border;
    if (effectiveBorderColor(node, border).value >> 24 == 0) continue;
    final geometry = layer.geometry;
    if (geometry.fill case final fill? when _containsFilledPath(fill, point)) {
      return true;
    }
    for (final stroke in geometry.strokes) {
      if (geometry.clip case final clip?
          when !_containsFilledPath(clip, point)) {
        continue;
      }
      if (stroke.clip case final clip? when !_containsFilledPath(clip, point)) {
        continue;
      }
      if (border.style == BorderLineStyle.dotted) {
        final radius = stroke.width / 2;
        if (stroke.dots.any((dot) => _borderDistance(dot, point) <= radius)) {
          return true;
        }
      } else {
        final paths = border.style == BorderLineStyle.solid
            ? [stroke.path]
            : stroke.dashes;
        if (paths.any((path) => _nearPath(path, point, stroke.width / 2))) {
          return true;
        }
      }
    }
  }
  return false;
}

bool _containsFilledPath(BorderVectorPath path, Vec2 point) {
  var inside = false;
  for (final contour in path.flattenedContours) {
    if (contour.length < 3) continue;
    var previous = contour.last;
    for (final current in contour) {
      if ((current.y > point.y) != (previous.y > point.y) &&
          point.x <
              (previous.x - current.x) *
                      (point.y - current.y) /
                      (previous.y - current.y) +
                  current.x) {
        inside = !inside;
      }
      previous = current;
    }
  }
  return inside;
}

bool _nearPath(BorderVectorPath path, Vec2 point, double radius) {
  final radiusSquared = radius * radius;
  for (final contour in path.flattenedContours) {
    for (var i = 1; i < contour.length; i++) {
      final start = contour[i - 1];
      final end = contour[i];
      final dx = end.x - start.x, dy = end.y - start.y;
      final lengthSquared = dx * dx + dy * dy;
      final progress = lengthSquared == 0
          ? 0.0
          : (((point.x - start.x) * dx + (point.y - start.y) * dy) /
                    lengthSquared)
                .clamp(0.0, 1.0);
      final closest = Vec2(start.x + dx * progress, start.y + dy * progress);
      if (_borderDistanceSquared(closest, point) <= radiusSquared) return true;
    }
  }
  return false;
}

double _borderDistance(Vec2 a, Vec2 b) =>
    math.sqrt(_borderDistanceSquared(a, b));
double _borderDistanceSquared(Vec2 a, Vec2 b) =>
    (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y);

BorderGeometry borderGeometry(
  DocumentNode node,
  NodeBorder border, {
  BorderWidths exterior = const BorderWidths.all(0),
  int maximumRepeats = 4096,
}) {
  if (node.size.width <= 0 ||
      node.size.height <= 0 ||
      border.widths.maximum == 0) {
    return const BorderGeometry();
  }
  final bounds = NodeBounds(
    node.position.x,
    node.position.y,
    node.size.width,
    node.size.height,
  );
  if (node is TextNode && border.textTarget == TextBorderTarget.glyphs) {
    return _outlineGeometry(
      textOutlineFor(node),
      border,
      exterior.maximum,
      maximumRepeats,
    );
  }
  if (supportsBorderSides(node, border)) {
    final radii = node is RectangleNode
        ? node.cornerRadii.clampedTo(node.size)
        : const CornerRadii.all(0);
    final original = _RoundedFrame(bounds, [
      for (final c in NodeCorner.values) Vec2(radii.at(c), radii.at(c)),
    ]);
    BorderWidths offset(double factor) => BorderWidths(
      top:
          (border.alignment == BorderAlignment.inside ? 0 : exterior.top) +
          border.widths.top * factor,
      right:
          (border.alignment == BorderAlignment.inside ? 0 : exterior.right) +
          border.widths.right * factor,
      bottom:
          (border.alignment == BorderAlignment.inside ? 0 : exterior.bottom) +
          border.widths.bottom * factor,
      left:
          (border.alignment == BorderAlignment.inside ? 0 : exterior.left) +
          border.widths.left * factor,
    );
    final factor = switch (border.alignment) {
      BorderAlignment.inside => 0.0,
      BorderAlignment.center => .5,
      BorderAlignment.outside => 1.0,
    };
    final outer = original.offset(offset(factor), 1)!;
    final inner = original.offset(offset(factor - 1), 1);
    final ring = BorderVectorPath([
      ...outer.path.commands,
      if (inner != null) ...inner.path.commands,
    ]);
    if (border.style == BorderLineStyle.solid) {
      return BorderGeometry(fill: ring);
    }
    final middle = original.offset(offset(factor - .5), 1);
    final contour = middle ?? original;
    if (border.widths.isUniform) {
      return BorderGeometry(
        clip: ring,
        strokes: [
          BorderStrokeGeometry(
            path: contour.path,
            width: middle == null ? border.widths.top * 2 : border.widths.top,
            nominalWidth: border.widths.top,
            style: border.style,
            border: border,
            maximumRepeats: maximumRepeats,
          ),
        ],
      );
    }
    final outsideCorners = _corners(outer.bounds);
    final insideCorners = inner == null
        ? List.filled(4, node.center)
        : _corners(inner.bounds);
    return BorderGeometry(
      clip: ring,
      strokes: [
        for (final side in NodeBorderSide.values)
          if (border.widths.at(side) > 0)
            BorderStrokeGeometry(
              path: contour.sidePath(side),
              width: border.style == BorderLineStyle.dashed
                  ? border.widths.maximum * 2
                  : border.widths.at(side),
              nominalWidth: border.widths.at(side),
              style: border.style,
              border: border,
              maximumRepeats: math.max(1, maximumRepeats ~/ 4),
              clip: _polygon([
                outsideCorners[side.index],
                outsideCorners[(side.index + 1) % 4],
                insideCorners[(side.index + 1) % 4],
                insideCorners[side.index],
              ]),
            ),
      ],
    );
  }
  if (!border.widths.isUniform) {
    throw ArgumentError('A primitive contour requires a uniform width');
  }
  final shape = node as ShapeNode;
  final path = shape.kind == ShapeKind.ellipse
      ? BorderVectorPath([
          BorderMove(Vec2(bounds.right, node.center.y)),
          for (var i = 0; i < 4; i++)
            BorderArc(
              node.center,
              Vec2(bounds.width / 2, bounds.height / 2),
              i * math.pi / 2,
              math.pi / 2,
            ),
          const BorderClose(),
        ])
      : _polygon([
          for (final p in shape.vertices)
            Vec2(
              bounds.left + p.x * bounds.width,
              bounds.top + p.y * bounds.height,
            ),
        ]);
  if (border.style != BorderLineStyle.solid ||
      (exterior.maximum > 0 && border.alignment != BorderAlignment.inside)) {
    return _outlineGeometry(path, border, exterior.maximum, maximumRepeats);
  }
  final w = border.widths.top;
  final clip = switch (border.alignment) {
    BorderAlignment.center => null,
    BorderAlignment.inside => path,
    BorderAlignment.outside => BorderVectorPath([
      ..._polygon(
        _corners(
          NodeBounds(
            bounds.left - w - 1,
            bounds.top - w - 1,
            bounds.width + 2 * w + 2,
            bounds.height + 2 * w + 2,
          ),
        ),
      ).commands,
      ...path.commands,
    ]),
  };
  return BorderGeometry(
    clip: clip,
    strokes: [
      BorderStrokeGeometry(
        path: path,
        width: border.alignment == BorderAlignment.center ? w : w * 2,
        nominalWidth: w,
        style: border.style,
      ),
    ],
  );
}

List<({NodeBorder border, BorderGeometry geometry})> nodeBorderGeometries(
  DocumentNode node,
) {
  final result = <({NodeBorder border, BorderGeometry geometry})>[];
  final exteriors = <TextBorderTarget, BorderWidths>{};
  final borders = bordersOf(node);
  final repeatLimit = math.max(1, 4096 ~/ math.max(1, borders.length));
  for (final border in borders) {
    final target = node is TextNode
        ? border.textTarget
        : TextBorderTarget.frame;
    final exterior = exteriors[target] ?? const BorderWidths.all(0);
    result.add((
      border: border,
      geometry: borderGeometry(
        node,
        border,
        exterior: exterior,
        maximumRepeats: repeatLimit,
      ),
    ));
    if (border.alignment != BorderAlignment.inside) {
      final factor = border.alignment == BorderAlignment.center ? .5 : 1;
      exteriors[target] = BorderWidths(
        top: exterior.top + border.widths.top * factor,
        right: exterior.right + border.widths.right * factor,
        bottom: exterior.bottom + border.widths.bottom * factor,
        left: exterior.left + border.widths.left * factor,
      );
    }
  }
  return result;
}

BorderGeometry _outlineGeometry(
  BorderVectorPath original,
  NodeBorder border,
  double exterior,
  int maximumRepeats,
) {
  final input = clipper.Clipper.unionD(
    clip: const [],
    subject: [
      for (final contour in original.flattenedContours)
        if (contour.length >= 3)
          [for (final p in contour) clipper.PointD(p.x, p.y)],
    ],
    fillRule: clipper.FillRule.nonZero,
    precision: 3,
  );
  if (input.isEmpty) return const BorderGeometry();
  clipper.PathsD offset(double value) => value.abs() < 1e-10
      ? input
      : clipper.Clipper.inflatePathsD(
          paths: input,
          delta: value,
          joinType: clipper.JoinType.round,
          endType: clipper.EndType.polygon,
          precision: 3,
          arcTolerance: .005,
        );
  final factor = switch (border.alignment) {
    BorderAlignment.inside => 0.0,
    BorderAlignment.center => .5,
    BorderAlignment.outside => 1.0,
  };
  final base = border.alignment == BorderAlignment.inside ? 0.0 : exterior;
  final width = border.widths.top;
  final outer = offset(base + factor * width),
      inner = offset(base + (factor - 1) * width);
  BorderVectorPath vectors(clipper.PathsD paths) => BorderVectorPath([
    for (final contour in paths)
      ..._polygon([for (final p in contour) Vec2(p.x, p.y)]).commands,
  ]);
  final ring = vectors(
    clipper.Clipper.differenceD(
      subject: outer,
      clip: inner,
      fillRule: clipper.FillRule.nonZero,
      precision: 3,
    ),
  );
  if (border.style == BorderLineStyle.solid) return BorderGeometry(fill: ring);
  var middle = offset(base + (factor - .5) * width);
  var brushWidth = width;
  if (middle.isEmpty) {
    middle = input;
    brushWidth = width * 2;
  }
  return BorderGeometry(
    clip: ring,
    strokes: [
      for (final contour in vectors(middle).contours)
        BorderStrokeGeometry(
          path: contour,
          width: brushWidth,
          nominalWidth: width,
          style: border.style,
          border: border,
          maximumRepeats: math.max(
            1,
            maximumRepeats ~/ math.max(1, middle.length),
          ),
        ),
    ],
  );
}

final class _RoundedFrame {
  _RoundedFrame(this.bounds, List<Vec2> corners)
    : corners = _fitCorners(bounds, corners);
  final NodeBounds bounds;
  final List<Vec2> corners;
  _RoundedFrame? offset(BorderWidths widths, double factor) {
    final b = NodeBounds(
      bounds.left - widths.left * factor,
      bounds.top - widths.top * factor,
      bounds.width + (widths.left + widths.right) * factor,
      bounds.height + (widths.top + widths.bottom) * factor,
    );
    if (b.width <= 0 || b.height <= 0) return null;
    double offsetRadius(double radius, double offset) {
      if (offset >= 0) return radius + offset;
      // Reduce the radius progressively instead of reaching a sharp corner.
      return radius / (1 - offset / radius);
    }

    Vec2 corner(int i, double x, double y) {
      final r = corners[i];
      if (r.x == 0 || r.y == 0) return const Vec2(0, 0);
      return Vec2(offsetRadius(r.x, x * factor), offsetRadius(r.y, y * factor));
    }

    return _RoundedFrame(b, [
      corner(0, widths.left, widths.top),
      corner(1, widths.right, widths.top),
      corner(2, widths.right, widths.bottom),
      corner(3, widths.left, widths.bottom),
    ]);
  }

  BorderArc arc(int index, double start, double sweep) {
    final r = corners[index];
    final center = switch (index) {
      0 => Vec2(bounds.left + r.x, bounds.top + r.y),
      1 => Vec2(bounds.right - r.x, bounds.top + r.y),
      2 => Vec2(bounds.right - r.x, bounds.bottom - r.y),
      _ => Vec2(bounds.left + r.x, bounds.bottom - r.y),
    };
    return BorderArc(center, r, start, sweep);
  }

  Iterable<BorderPathCommand> _arcCommands(BorderArc a) sync* {
    if (a.radius.x > 0 && a.radius.y > 0) {
      yield a;
    } else {
      yield BorderLine(a.at(a.start + a.sweep));
    }
  }

  BorderVectorPath get path => BorderVectorPath([
    BorderMove(arc(0, -math.pi / 2, 0).at(-math.pi / 2)),
    for (var i = 1; i <= 4; i++) ...[
      BorderLine(
        arc(
          i % 4,
          -math.pi / 2 + (i - 1) * math.pi / 2,
          math.pi / 2,
        ).at(-math.pi / 2 + (i - 1) * math.pi / 2),
      ),
      ..._arcCommands(
        arc(i % 4, -math.pi / 2 + (i - 1) * math.pi / 2, math.pi / 2),
      ),
    ],
    const BorderClose(),
  ]);
  BorderVectorPath sidePath(NodeBorderSide side) {
    final first = side.index, second = (first + 1) % 4;
    final start = -math.pi * .75 + first * math.pi / 2;
    final a = arc(first, start, math.pi / 4);
    final b = arc(second, start + math.pi / 4, math.pi / 4);
    return BorderVectorPath([
      BorderMove(a.at(start)),
      ..._arcCommands(a),
      BorderLine(b.at(b.start)),
      ..._arcCommands(b),
    ]);
  }
}

List<Vec2> _fitCorners(NodeBounds b, List<Vec2> corners) {
  var scale = 1.0;
  for (final (length, sum) in [
    (b.width, corners[0].x + corners[1].x),
    (b.width, corners[2].x + corners[3].x),
    (b.height, corners[0].y + corners[3].y),
    (b.height, corners[1].y + corners[2].y),
  ]) {
    if (sum > 0) scale = math.min(scale, length / sum);
  }
  return [
    for (final r in corners)
      r.x == 0 || r.y == 0 ? const Vec2(0, 0) : Vec2(r.x * scale, r.y * scale),
  ];
}

List<Vec2> _corners(NodeBounds b) => [
  Vec2(b.left, b.top),
  Vec2(b.right, b.top),
  Vec2(b.right, b.bottom),
  Vec2(b.left, b.bottom),
];
BorderVectorPath _polygon(List<Vec2> points) => BorderVectorPath([
  BorderMove(points.first),
  for (final point in points.skip(1)) BorderLine(point),
  const BorderClose(),
]);
String _n(double v) => v.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
