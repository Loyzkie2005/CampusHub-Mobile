import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The user's exact menu paths, tinted for the current header surface.
class MenuIcon extends StatelessWidget {
  const MenuIcon({super.key, this.size = 24, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/menu.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
