import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../home/home_preview_cards.dart' show HomeAppColors;
import 'favorite_like_burst.dart';

/// Heart button on product photos (Home, Marketplace, You May Also Like).
///
/// A 32px visible circle centered in a 44x44 tap target. Place it with
/// `Positioned(top: FavoriteHeartButton.inset, right: FavoriteHeartButton.inset)`
/// so the circle sits 8px from the photo's top and right edges.
///
/// - Not saved: white 88% fill, 1px white 95% border, navy 14% shadow,
///   navy Lucide outline heart (17px).
/// - Saved: same white 88% circle and border/shadow, gold (#FCB315) filled heart.
/// - Tap: haptic tick and a 1.0 → 1.15 → 1.0 pop (180ms, easeOutBack); the
///   fill and icon change animate over 150ms.
class FavoriteHeartButton extends StatefulWidget {
  const FavoriteHeartButton({
    super.key,
    required this.saved,
    required this.onToggle,
  });

  final bool saved;
  final VoidCallback onToggle;

  static const double tapTarget = 44;
  static const double circle = 32;

  /// Offset from the photo corner that puts the circle 8px inside it:
  /// 8 - (44 - 32) / 2 = 2.
  static const double inset = 8 - (tapTarget - circle) / 2;

  @override
  State<FavoriteHeartButton> createState() => _FavoriteHeartButtonState();
}

class _FavoriteHeartButtonState extends State<FavoriteHeartButton>
    with SingleTickerProviderStateMixin {
  static const _change = Duration(milliseconds: 150);

  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  // The curve is applied per step: easeOutBack overshoots past 1.0, which a
  // TweenSequence's own input must never do.
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.15,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 50,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.15,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 50,
    ),
  ]).animate(_pop);

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  void _tap() {
    HapticFeedback.lightImpact();
    if (!MediaQuery.disableAnimationsOf(context)) _pop.forward(from: 0);
    widget.onToggle();
  }

  @override
  Widget build(BuildContext context) {
    final saved = widget.saved;
    final label = saved ? 'Remove from favorites' : 'Add to favorites';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        toggled: saved,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('favorite-heart-target'),
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: SizedBox.square(
            dimension: FavoriteHeartButton.tapTarget,
            child: Center(
              child: ScaleTransition(
                scale: _scale,
                child: AnimatedContainer(
                  key: const ValueKey('favorite-heart-circle'),
                  duration: _change,
                  width: FavoriteHeartButton.circle,
                  height: FavoriteHeartButton.circle,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: HomeAppColors.white.withValues(alpha: .88),
                    border: Border.all(
                      color: HomeAppColors.white.withValues(alpha: .95),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: HomeAppColors.navy.withValues(alpha: .14),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: FavoriteLikeBurst(
                    saved: saved,
                    child: AnimatedSwitcher(
                      duration: _change,
                      child: Icon(
                        // Lucide icons are outline only, so the saved (filled)
                        // heart uses Material's filled heart.
                        saved ? Icons.favorite_rounded : LucideIcons.heart,
                        key: ValueKey(saved),
                        size: 17,
                        color: saved
                            ? const Color(0xFFFCB315)
                            : HomeAppColors.navy,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
