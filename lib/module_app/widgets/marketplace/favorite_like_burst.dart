import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/favorite_like_burst_controllers.dart';

/// Plays the supplied Lottie heart once when a favorite becomes saved.
///
/// It is purely visual: the parent still owns the favorite state, persistence,
/// haptics, and tap handling. Already-saved items do not replay on first build.
class FavoriteLikeBurst extends StatefulWidget {
  const FavoriteLikeBurst({
    super.key,
    required this.saved,
    required this.child,
    this.size = 56,
  });

  final bool saved;
  final Widget child;
  final double size;

  @override
  State<FavoriteLikeBurst> createState() => _FavoriteLikeBurstState();
}

class _FavoriteLikeBurstState extends State<FavoriteLikeBurst>
    with SingleTickerProviderStateMixin {
  late final FavoriteLikeBurstController _screen = FavoriteLikeBurstController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<FavoriteLikeBurstController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _screen.change(() => _screen._showAnimation = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant FavoriteLikeBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.saved && widget.saved) {
      if (MediaQuery.maybeOf(context)?.disableAnimations == true) return;
      _screen._showAnimation = true;
      if (_controller.duration != null) _controller.forward(from: 0);
    } else if (oldWidget.saved && !widget.saved && _screen._showAnimation) {
      _controller.stop();
      _screen._showAnimation = false;
    }
  }

  @override
  void dispose() {
    _screen.onDelete();
    _controller.dispose();
    super.dispose();
  }

  Widget _buildView(BuildContext context) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      widget.child,
      if (_screen._showAnimation)
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: OverflowBox(
                minWidth: widget.size,
                maxWidth: widget.size,
                minHeight: widget.size,
                maxHeight: widget.size,
                child: SizedBox.square(
                  dimension: widget.size,
                  child: Lottie.asset(
                    'assets/animations/like.json',
                    key: const ValueKey('favorite-like-animation'),
                    controller: _controller,
                    repeat: false,
                    delegates: LottieDelegates(
                      values: [
                        ValueDelegate.color(const [
                          '**',
                        ], value: const Color(0xFFFCB315)),
                      ],
                    ),
                    onLoaded: (composition) {
                      if (!mounted) return;
                      _controller.duration = composition.duration;
                      if (_screen._showAnimation && !_controller.isAnimating) {
                        _controller.forward(from: 0);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
