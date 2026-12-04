import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Lucide glyphs shared by the Home activity rail, tree and library cards.
enum HomeOutlineKind { folder, project, template, component }

class HomeOutlineIcon extends StatelessWidget {
  const HomeOutlineIcon({
    super.key,
    required this.kind,
    required this.color,
    this.size = 18,
  });

  final HomeOutlineKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = switch (kind) {
      HomeOutlineKind.folder => 'assets/icons/lucide-folder.svg',
      HomeOutlineKind.project => 'assets/icons/lucide-box.svg',
      HomeOutlineKind.template => 'assets/icons/lucide-file-box.svg',
      HomeOutlineKind.component => 'assets/icons/lucide-blocks.svg',
    };
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
