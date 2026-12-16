import 'package:get/get.dart' show GetBuilder;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../screens/cart_screen.dart';
import '../controllers/cart_controller.dart';

class CartIconButton extends StatefulWidget {
  const CartIconButton({
    super.key,
    this.iconColor = const Color(0xFF142B47),
    this.badgeKey,
    this.onPressed,
    this.icon = LucideIcons.shoppingBag,
  });

  final Color iconColor;
  final GlobalKey? badgeKey;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  State<CartIconButton> createState() => _CartIconButtonState();
}

class _CartIconButtonState extends State<CartIconButton> {
  final _focus = FocusNode(debugLabel: 'Cart');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _openCart(BuildContext context) {
    // Prevent the previous route from restoring focus to this button on Back.
    _focus.unfocus();
    if (widget.onPressed != null) {
      widget.onPressed!();
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CartScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<CartController>(
      init: CartController.instance,
      global: false,
      autoRemove: false,
      builder: (controller) {
        final count = CartController.instance.itemCount;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              key: widget.badgeKey ?? CartController.cartIconKey,
              focusNode: _focus,
              // Keep the name for screen readers without a floating tooltip.
              hoverColor: Colors.transparent,
              onPressed: () => _openCart(context),
              icon: Icon(
                widget.icon,
                color: widget.iconColor,
                semanticLabel: 'Cart',
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IgnorePointer(
                child: CartBadgeBounce(
                  count: count,
                  child: count <= 0
                      ? const SizedBox.shrink()
                      : Container(
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFCB315),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF142B47),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Gives a cart count badge a small bounce (1.0 → 1.3 → 1.0, 260ms) whenever
/// [count] goes up, including the first item. Keep it mounted while the count
/// is 0 (pass an empty child) so the 0 → 1 change is seen. No bounce with
/// reduced motion.
class CartBadgeBounce extends StatefulWidget {
  const CartBadgeBounce({super.key, required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  State<CartBadgeBounce> createState() => _CartBadgeBounceState();
}

class _CartBadgeBounceState extends State<CartBadgeBounce>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.3,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 45,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.3,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 55,
    ),
  ]).animate(_bounce);

  @override
  void didUpdateWidget(covariant CartBadgeBounce oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > oldWidget.count &&
        !MediaQuery.disableAnimationsOf(context)) {
      _bounce.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}
