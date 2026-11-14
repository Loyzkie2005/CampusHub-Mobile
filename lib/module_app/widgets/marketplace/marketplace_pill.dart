import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart' show HomeAppColors;

/// One pill shared by the Marketplace category chips (row and sheet), the
/// sort chips and the Filter button, so border, radius, shadow and tap colors
/// can never drift apart.
///
/// Unselected: white fill, 1px #E2E8F0 border, ink #17172A text (600),
/// navy icon. Selected: navy #1A1851 fill and border, white text (700), gold
/// #FCB315 icon or check. Gold is only ever a small accent.
class MarketplacePill extends StatelessWidget {
  const MarketplacePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showCheckWhenSelected = false,
    this.unselectedLabelColor = HomeAppColors.ink,
    this.height = defaultHeight,
    this.padding = defaultPadding,
    this.fontSize = 12,
    this.checkSize = 14,
    this.semanticLabel,
  });

  static const double defaultHeight = 38;
  static const double radius = 20;
  static const EdgeInsets defaultPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );
  static const Color gold = HomeAppColors.bundleGold; // #FCB315
  static const List<BoxShadow> shadow = [
    BoxShadow(color: Color(0x08000000), blurRadius: 2, offset: Offset(0, 1)),
  ];
  static const Duration animation = Duration(milliseconds: 200);

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Leading icon (row chips, Filter button): navy, gold when selected.
  final IconData? icon;

  /// Sheet chips: small gold check before the label when selected.
  final bool showCheckWhenSelected;

  /// Label color when unselected: ink for chips, navy for the Filter button.
  final Color unselectedLabelColor;
  final double height;
  final EdgeInsets padding;

  /// Label size: 12 in the chip row, 14 in the filter sheet.
  final double fontSize;

  /// Gold check size when [showCheckWhenSelected] (sheet chips use 15).
  final double checkSize;

  /// Overrides the spoken label (for example "Filters, active").
  final String? semanticLabel;

  /// Ripple colors per fill: navy tint on white, white tint on navy.
  static Color splashFor({required bool selected}) => selected
      ? HomeAppColors.white.withValues(alpha: .16)
      : HomeAppColors.navy.withValues(alpha: .10);
  static Color highlightFor({required bool selected}) => selected
      ? HomeAppColors.white.withValues(alpha: .08)
      : HomeAppColors.navy.withValues(alpha: .06);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      // t = 0 (unselected) .. 1 (selected): keeps the 200ms color animation
      // while the fill lives on a Material so the ripple paints above it.
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: selected ? 1 : 0),
        duration: animation,
        builder: (context, t, _) {
          final fill = Color.lerp(HomeAppColors.white, HomeAppColors.navy, t)!;
          final outline = Color.lerp(
            HomeAppColors.border,
            HomeAppColors.navy,
            t,
          )!;
          final text = Color.lerp(
            unselectedLabelColor,
            HomeAppColors.white,
            t,
          )!;
          final iconColor = Color.lerp(HomeAppColors.navy, gold, t)!;
          return DecoratedBox(
            decoration: const ShapeDecoration(
              shape: StadiumBorder(),
              shadows: shadow,
            ),
            child: Material(
              color: fill,
              shape: StadiumBorder(side: BorderSide(color: outline)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                splashColor: splashFor(selected: selected),
                highlightColor: highlightFor(selected: selected),
                hoverColor: highlightFor(selected: selected),
                focusColor: highlightFor(selected: selected),
                child: Container(
                  height: height,
                  padding: padding,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 15, color: iconColor),
                        const SizedBox(width: 6),
                      ] else if (showCheckWhenSelected && selected) ...[
                        Icon(Icons.check_rounded, size: checkSize, color: gold),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        label,
                        style: InterTypography.text(
                          color: text,
                          fontSize: fontSize,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
