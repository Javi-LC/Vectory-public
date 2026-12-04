import 'dart:math' as math;
import 'dart:convert';

import '../model/vectory_document.dart';
import '../model/border_geometry.dart';
import '../model/text_outline.dart';

final class SvgDocumentEncoder {
  const SvgDocumentEncoder();

  String encode(Artboard artboard) {
    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'width="${_number(artboard.size.width)}" '
        'height="${_number(artboard.size.height)}" '
        'viewBox="0 0 ${_number(artboard.size.width)} '
        '${_number(artboard.size.height)}">',
      )
      ..writeln(
        '  <rect width="100%" height="100%" '
        '${_paintAttributes(artboard.background, 'fill')} />',
      );

    final ids = <String>{};
    void reserve(DocumentNode node) {
      ids.add(node.id);
      ids.add('vectory-gradient-${node.id}');
      ids.add('vectory-texture-${node.id}');
      if (node is GroupNode) {
        for (final child in node.children) {
          reserve(child);
        }
      }
    }

    for (final node in artboard.nodes) {
      reserve(node);
    }
    for (final node in artboard.nodes) {
      _writeNode(buffer, node, '  ', ids);
    }
    buffer.writeln('</svg>');
    return buffer.toString();
  }

  void _writeNode(
    StringBuffer buffer,
    DocumentNode node,
    String indent,
    Set<String> ids,
  ) {
    if (!node.visible) return;
    if (node is TextNode && node.format != null) {
      throw const FormatException(
        'El texto con formato requiere PNG para conservar su composición.',
      );
    }
    if (node.glass != null) {
      throw const FormatException(
        'El cristal no está disponible en SVG. Exporta como PNG para conservarlo.',
      );
    }
    final layers = textureLayersOf(node);
    String? texturePaint;
    if (layers.isNotEmpty) {
      final explicitLayers = switch (node) {
        RectangleNode() => node.textureLayers,
        ShapeNode() => node.textureLayers,
        TextNode() => node.textureLayers,
        _ => const <ImageTextureLayer>[],
      };
      if (explicitLayers.any(
        (layer) => layer.mode != TextureFillMode.stretch,
      )) {
        throw const FormatException(
          'Las texturas repetidas requieren SVG con patrones independientes. Exporta como PNG para conservarlas.',
        );
      }
      final id = 'vectory-texture-${_escape(node.id)}';
      final baseColor = switch (node) {
        RectangleNode() => node.fill,
        ShapeNode() => node.fill,
        TextNode() => node.color,
        _ => const ArgbColor(0xffffffff),
      };
      final includeBase = switch (node) {
        RectangleNode() => node.includeBaseColor,
        ShapeNode() => node.includeBaseColor,
        TextNode() => node.includeBaseColor,
        _ => false,
      };
      buffer.writeln(
        '$indent<defs><pattern id="$id" patternUnits="userSpaceOnUse" x="${_number(node.position.x)}" y="${_number(node.position.y)}" width="${_number(node.size.width)}" height="${_number(node.size.height)}">',
      );
      if (includeBase) {
        buffer.writeln(
          '<rect x="${_number(node.position.x)}" y="${_number(node.position.y)}" width="${_number(node.size.width)}" height="${_number(node.size.height)}" ${_paintAttributes(_opaque(baseColor), 'fill')}/>',
        );
      }
      for (final layer in layers) {
        buffer.writeln(
          '<image href="${_textureDataUri(layer.texture)}" x="${_number(node.position.x)}" y="${_number(node.position.y)}" width="${_number(node.size.width)}" height="${_number(node.size.height)}" opacity="${_number(layer.opacity)}" preserveAspectRatio="none" />',
        );
      }
      buffer.writeln('</pattern></defs>');
      texturePaint =
          'fill="url(#$id)" fill-opacity="${_number(((baseColor.value >> 24) & 255) / 255)}"';
    }
    final gradient = gradientOf(node);
    String? gradientPaint;
    if (gradient != null) {
      if (gradient.kind == GradientKind.angular) {
        throw const FormatException(
          'El degradado angular no está disponible en SVG. Exporta como PNG para conservarlo.',
        );
      }
      final id = 'vectory-gradient-${_escape(node.id)}';
      final tag = gradient.kind == GradientKind.linear
          ? 'linearGradient'
          : 'radialGradient';
      final cx = node.position.x + gradient.center.x * node.size.width;
      final cy = node.position.y + gradient.center.y * node.size.height;
      final geometry = gradient.kind == GradientKind.linear
          ? 'x1="${_number(node.center.x - math.cos(gradient.angle) * node.size.width / 2)}" y1="${_number(node.center.y - math.sin(gradient.angle) * node.size.height / 2)}" x2="${_number(node.center.x + math.cos(gradient.angle) * node.size.width / 2)}" y2="${_number(node.center.y + math.sin(gradient.angle) * node.size.height / 2)}"'
          : 'cx="${_number(cx)}" cy="${_number(cy)}" r="${_number(math.min(node.size.width, node.size.height) * gradient.radius)}"';
      buffer.writeln(
        '$indent<defs><$tag id="$id" gradientUnits="userSpaceOnUse" $geometry>',
      );
      for (final stop in gradient.stops) {
        buffer.writeln(
          '$indent<stop offset="${_number(stop.position)}" ${_paintAttributes(stop.color, 'stop-color').replaceAll('stop-color-opacity', 'stop-opacity')} />',
        );
      }
      buffer.writeln('$indent</$tag></defs>');
      final baseColor = switch (node) {
        RectangleNode() => node.fill,
        ShapeNode() => node.fill,
        TextNode() => node.color,
        _ => const ArgbColor(0xffffffff),
      };
      gradientPaint =
          'fill="url(#$id)" fill-opacity="${_number(((baseColor.value >> 24) & 255) / 255)}"';
    }
    switch (node) {
      case ShapeNode():
        final paint =
            (texturePaint ??
            gradientPaint ??
            _paintAttributes(node.fill, 'fill'));
        final transform = _rotationTransform(node);
        if (node.kind == ShapeKind.ellipse) {
          buffer.writeln(
            '$indent<ellipse id="${_escape(node.id)}" cx="${_number(node.center.x)}" cy="${_number(node.center.y)}" rx="${_number(node.size.width / 2)}" ry="${_number(node.size.height / 2)}" $transform$paint />',
          );
        } else {
          final points = node.vertices
              .map(
                (p) =>
                    '${_number(node.position.x + p.x * node.size.width)},${_number(node.position.y + p.y * node.size.height)}',
              )
              .join(' ');
          buffer.writeln(
            '$indent<polygon id="${_escape(node.id)}" points="$points" $transform$paint />',
          );
        }
      case RectangleNode():
        if (node.cornerRadii.isUniform) {
          buffer.writeln(
            '$indent<rect id="${_escape(node.id)}" '
            'x="${_number(node.position.x)}" '
            'y="${_number(node.position.y)}" '
            'width="${_number(node.size.width)}" '
            'height="${_number(node.size.height)}" '
            'rx="${_number(node.cornerRadius)}" '
            '${_rotationTransform(node)}'
            '${(texturePaint ?? gradientPaint ?? _paintAttributes(node.fill, 'fill'))} />',
          );
        } else {
          buffer.writeln(
            '$indent<path id="${_escape(node.id)}" '
            'd="${_roundedRectPath(node)}" '
            '${_rotationTransform(node)}'
            '${(texturePaint ?? gradientPaint ?? _paintAttributes(node.fill, 'fill'))} />',
          );
        }
      case TextNode():
        if (hasGlyphBorders(node)) {
          final outline = textOutlineFor(node);
          buffer.writeln(
            '$indent<path id="${_escape(node.id)}" d="${outline.svgData}" fill-rule="nonzero" ${_rotationTransform(node)}${texturePaint ?? gradientPaint ?? _paintAttributes(node.color, 'fill')} />',
          );
        } else {
          buffer.writeln(
            '$indent<text id="${_escape(node.id)}" '
            'x="${_number(node.position.x)}" '
            'y="${_number(node.position.y)}" '
            'font-family="sans-serif" '
            'font-size="${_number(node.fontSize)}" '
            'font-weight="700" dominant-baseline="hanging" '
            '${_rotationTransform(node)}'
            '${(texturePaint ?? gradientPaint ?? _paintAttributes(node.color, 'fill'))}>'
            '${_escape(node.text)}</text>',
          );
        }
      case GroupNode():
        buffer.writeln('$indent<g id="${_escape(node.id)}">');
        for (final child in node.children) {
          _writeNode(buffer, child, '$indent  ', ids);
        }
        buffer.writeln('$indent</g>');
      case ImageNode():
        buffer.writeln(
          '$indent<image id="${_escape(node.id)}" '
          'x="${_number(node.position.x)}" y="${_number(node.position.y)}" '
          'width="${_number(node.size.width)}" height="${_number(node.size.height)}" '
          'opacity="${_number(node.opacity)}" preserveAspectRatio="none" '
          '${_rotationTransform(node)}href="${_textureDataUri(node.image)}" />',
        );
    }
    _writeBorder(buffer, node, indent, ids);
  }

  void _writeBorder(
    StringBuffer buffer,
    DocumentNode node,
    String indent,
    Set<String> ids,
  ) {
    for (final layer in nodeBorderGeometries(node)) {
      final border = layer.border, geometry = layer.geometry;
      final color = effectiveBorderColor(node, border);
      final prefix = _newBorderId(ids);
      final paintId = _newBorderId(ids);
      String? textureId;
      final borderLayers = border.textureLayers.isNotEmpty
          ? border.textureLayers
          : border.texture == null
          ? const <ImageTextureLayer>[]
          : [ImageTextureLayer(texture: border.texture!)];
      if (borderLayers.isNotEmpty) {
        if (border.textureLayers.any(
          (layer) => layer.mode != TextureFillMode.stretch,
        )) {
          throw const FormatException(
            'Las texturas repetidas de borde requieren PNG.',
          );
        }
        final bounds = node.unrotatedVisualBounds;
        textureId = _newBorderId(ids);
        buffer.writeln(
          '$indent<defs><pattern id="$textureId" patternUnits="userSpaceOnUse" x="${_number(bounds.left)}" y="${_number(bounds.top)}" width="${_number(bounds.width)}" height="${_number(bounds.height)}">',
        );
        if (border.includeBaseColor) {
          buffer.writeln(
            '<rect x="${_number(bounds.left)}" y="${_number(bounds.top)}" width="${_number(bounds.width)}" height="${_number(bounds.height)}" ${_paintAttributes(_opaque(color), 'fill')}/>',
          );
        }
        for (final layer in borderLayers) {
          buffer.writeln(
            '<image href="${_textureDataUri(layer.texture)}" x="${_number(bounds.left)}" y="${_number(bounds.top)}" width="${_number(bounds.width)}" height="${_number(bounds.height)}" opacity="${_number(layer.opacity)}" preserveAspectRatio="none" />',
          );
        }
        buffer.writeln('</pattern></defs>');
      }
      String paint(String channel) => textureId != null
          ? '$channel="url(#$textureId)" $channel-opacity="${_number(((color.value >> 24) & 255) / 255)}"'
          : border.gradient == null
          ? _paintAttributes(color, channel)
          : '$channel="url(#$paintId)" $channel-opacity="${_number(((color.value >> 24) & 255) / 255)}"';
      final gradient = border.gradient;
      buffer.writeln('$indent<g ${_rotationTransform(node).trim()}>');
      if (gradient != null) {
        _writeBorderGradient(buffer, node, gradient, paintId, indent);
      }
      if (geometry.fill case final fill?) {
        buffer.writeln(
          '$indent  <path d="${fill.svgData}" fill-rule="evenodd" ${paint('fill')} />',
        );
      } else {
        if (geometry.clip case final clip?) {
          buffer.writeln(
            '$indent  <defs><clipPath id="$prefix" clipPathUnits="userSpaceOnUse"><path d="${clip.svgData}" clip-rule="evenodd" /></clipPath></defs>',
          );
          buffer.writeln('$indent  <g clip-path="url(#$prefix)">');
        }
        for (final stroke in geometry.strokes) {
          final id = _newBorderId(ids);
          if (stroke.clip case final clip?) {
            buffer.writeln(
              '$indent  <defs><clipPath id="$id" clipPathUnits="userSpaceOnUse"><path d="${clip.svgData}" /></clipPath></defs>',
            );
          }
          final clip = stroke.clip == null ? '' : 'clip-path="url(#$id)" ';
          if (border.style == BorderLineStyle.dotted) {
            for (final point in stroke.dots) {
              if (stroke.cap == BorderCap.round) {
                buffer.writeln(
                  '$indent  <circle cx="${_number(point.x)}" cy="${_number(point.y)}" r="${_number(stroke.width / 2)}" ${paint('fill')} $clip/>',
                );
              } else {
                buffer.writeln(
                  '$indent  <rect x="${_number(point.x - stroke.width / 2)}" y="${_number(point.y - stroke.width / 2)}" width="${_number(stroke.width)}" height="${_number(stroke.width)}" ${paint('fill')} $clip/>',
                );
              }
            }
          } else {
            for (final path
                in border.style == BorderLineStyle.solid
                    ? [stroke.path]
                    : stroke.dashes) {
              buffer.writeln(
                '$indent  <path d="${path.svgData}" fill="none" ${paint('stroke')} stroke-width="${_number(stroke.width)}" stroke-linejoin="round" stroke-linecap="${stroke.cap == BorderCap.round ? 'round' : 'butt'}" $clip/>',
              );
            }
          }
        }
        if (geometry.clip != null) buffer.writeln('$indent  </g>');
      }
      buffer.writeln('$indent</g>');
    }
  }

  void _writeBorderGradient(
    StringBuffer buffer,
    DocumentNode node,
    FillGradient gradient,
    String id,
    String indent,
  ) {
    if (gradient.kind == GradientKind.angular) {
      throw const FormatException(
        'El degradado angular no está disponible en SVG. Exporta como PNG para conservarlo.',
      );
    }
    final tag = gradient.kind == GradientKind.linear
        ? 'linearGradient'
        : 'radialGradient';
    final geometry = gradient.kind == GradientKind.linear
        ? 'x1="${_number(node.center.x - math.cos(gradient.angle) * node.size.width / 2)}" y1="${_number(node.center.y - math.sin(gradient.angle) * node.size.height / 2)}" x2="${_number(node.center.x + math.cos(gradient.angle) * node.size.width / 2)}" y2="${_number(node.center.y + math.sin(gradient.angle) * node.size.height / 2)}"'
        : 'cx="${_number(node.position.x + gradient.center.x * node.size.width)}" cy="${_number(node.position.y + gradient.center.y * node.size.height)}" r="${_number(math.min(node.size.width, node.size.height) * gradient.radius)}"';
    buffer.writeln(
      '$indent<defs><$tag id="$id" gradientUnits="userSpaceOnUse" $geometry>',
    );
    for (final stop in gradient.stops) {
      buffer.writeln(
        '$indent<stop offset="${_number(stop.position)}" ${_paintAttributes(stop.color, 'stop-color').replaceAll('stop-color-opacity', 'stop-opacity')} />',
      );
    }
    buffer.writeln('$indent</$tag></defs>');
  }

  String _newBorderId(Set<String> ids) {
    var index = ids.length;
    while (ids.contains('vectory-border-$index')) {
      index++;
    }
    final id = 'vectory-border-$index';
    ids.add(id);
    return id;
  }

  String _textureDataUri(ImageTexture texture) =>
      'data:${texture.mimeType};base64,${base64Encode(texture.bytes)}';

  ArgbColor _opaque(ArgbColor color) =>
      ArgbColor(0xff000000 | (color.value & 0x00ffffff));

  String _rotationTransform(DocumentNode node) {
    if (node.rotationRadians == 0) return '';
    final center = node.center;
    return 'transform="rotate('
        '${_number(node.rotationRadians * 180 / math.pi)} '
        '${_number(center.x)} ${_number(center.y)})" ';
  }

  String _roundedRectPath(RectangleNode node) {
    final left = node.position.x;
    final top = node.position.y;
    final right = left + node.size.width;
    final bottom = top + node.size.height;
    final maxRadius = math.min(node.size.width, node.size.height) / 2;
    final tl = node.cornerRadii.topLeft.clamp(0.0, maxRadius);
    final tr = node.cornerRadii.topRight.clamp(0.0, maxRadius);
    final br = node.cornerRadii.bottomRight.clamp(0.0, maxRadius);
    final bl = node.cornerRadii.bottomLeft.clamp(0.0, maxRadius);
    final path = StringBuffer()
      ..write('M ${_number(left + tl)} ${_number(top)}')
      ..write(' H ${_number(right - tr)}');
    if (tr > 0) {
      path.write(
        ' A ${_number(tr)} ${_number(tr)} 0 0 1 '
        '${_number(right)} ${_number(top + tr)}',
      );
    } else {
      path.write(' L ${_number(right)} ${_number(top)}');
    }
    path.write(' V ${_number(bottom - br)}');
    if (br > 0) {
      path.write(
        ' A ${_number(br)} ${_number(br)} 0 0 1 '
        '${_number(right - br)} ${_number(bottom)}',
      );
    } else {
      path.write(' L ${_number(right)} ${_number(bottom)}');
    }
    path.write(' H ${_number(left + bl)}');
    if (bl > 0) {
      path.write(
        ' A ${_number(bl)} ${_number(bl)} 0 0 1 '
        '${_number(left)} ${_number(bottom - bl)}',
      );
    } else {
      path.write(' L ${_number(left)} ${_number(bottom)}');
    }
    path.write(' V ${_number(top + tl)}');
    if (tl > 0) {
      path.write(
        ' A ${_number(tl)} ${_number(tl)} 0 0 1 '
        '${_number(left + tl)} ${_number(top)}',
      );
    } else {
      path.write(' L ${_number(left)} ${_number(top)}');
    }
    path.write(' Z');
    return path.toString();
  }

  String _paintAttributes(ArgbColor color, String property) {
    final rgb = (color.value & 0x00ffffff)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    final alpha = (color.value >> 24) & 0xff;
    if (alpha == 0xff) {
      return '$property="#$rgb"';
    }
    final opacity = _number(alpha / 255);
    return '$property="#$rgb" $property-opacity="$opacity"';
  }

  String _number(double value) {
    if (!value.isFinite) {
      throw FormatException('SVG values must be finite: $value');
    }
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '');
  }

  String _escape(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('"', '&quot;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }
}
