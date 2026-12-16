import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_typography.dart';
import 'home/home_preview_cards.dart' show HomeAppColors;
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/add_to_cart_feedback_controllers.dart';

/// Add-to-cart confirmation: a brief full-screen navy dim (60%) with the gold
/// cart → check Lottie and "Added to cart" in white (or a white alert and
/// "Couldn't add to cart"). No card. It ignores touches, so taps go through
/// to the page and it never needs dismissing. Only one overlay exists at a
/// time: another add while it shows restarts the animation.
class AddToCartFeedback {
  AddToCartFeedback._();

  static const asset = 'assets/animations/add_to_cart.json';
  static const successMessage = 'Added to cart';
  static const failureMessage = "Couldn't add to cart";

  static OverlayEntry? _entry;
  static final GlobalKey<_AddToCartOverlayState> _overlayKey = GlobalKey();

  static void alreadyInCart(BuildContext context, String productName) {
    _dismiss();
    showNotice(context, '$productName is already in your cart.');
  }

  static void showNotice(
    BuildContext context,
    String message, {
    VoidCallback? onUndo,
  }) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: HomeAppColors.navy,
          duration: const Duration(seconds: 3),
          // Flutter otherwise keeps snack bars with an action open.
          persist: false,
          content: Text(message, style: const TextStyle(color: Colors.white)),
          action: onUndo == null
              ? null
              : SnackBarAction(
                  label: 'Undo',
                  textColor: HomeAppColors.gold,
                  onPressed: onUndo,
                ),
        ),
      );
  }

  /// Shows the success overlay, or the alert overlay when [success] is false.
  static void show(BuildContext context, {bool success = true}) {
    final message = success ? successMessage : failureMessage;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      ),
    );

    final current = _overlayKey.currentState;
    if (_entry != null && _entry!.mounted && current != null) {
      current.restart(success: success);
      return;
    }
    _dismiss();
    final entry = OverlayEntry(
      builder: (_) => _AddToCartOverlay(
        key: _overlayKey,
        success: success,
        onDone: _dismiss,
      ),
    );
    _entry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  static void _dismiss() {
    final entry = _entry;
    _entry = null;
    if (entry == null) return;
    // remove() is safe even when the overlay is already gone (it then only
    // detaches), and dispose() requires it to run first.
    entry.remove();
    entry.dispose();
  }
}

class _AddToCartOverlay extends StatefulWidget {
  const _AddToCartOverlay({
    super.key,
    required this.success,
    required this.onDone,
  });

  final bool success;
  final VoidCallback onDone;

  @override
  State<_AddToCartOverlay> createState() => _AddToCartOverlayState();
}

class _AddToCartOverlayState extends State<_AddToCartOverlay>
    with TickerProviderStateMixin {
  late final _AddToCartOverlayController _screen = _AddToCartOverlayController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<_AddToCartOverlayController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  static const _fadeIn = Duration(milliseconds: 150);
  static const _fadeOut = Duration(milliseconds: 200);

  /// Length of add_to_cart.json (75 frames at 30 fps); replaced by the loaded
  /// composition's own duration.
  static const _playLength = Duration(milliseconds: 2500);

  /// Visible time before the fade-out: the check has landed by ~1.9s.
  static const _visible = Duration(milliseconds: 1900);

  /// Reduced motion holds the final frame this long.
  static const _reducedHold = Duration(milliseconds: 1200);

  /// Reduced-motion "final frame": frame 72 of 75. The check layer ends at
  /// frame 74, so the very last frame (1.0) would show no check.
  static const _restFrame = 72 / 75;

  late final AnimationController _presence = AnimationController(
    vsync: this,
    duration: _fadeIn,
    reverseDuration: _fadeOut,
  );
  late final AnimationController _lottie = AnimationController(
    vsync: this,
    duration: _playLength,
  );

  /// Times how long the overlay stays. A controller (not a Timer) so it runs
  /// on the same frame clock as the other animations.
  late final AnimationController _visibleClock = AnimationController(
    vsync: this,
    duration: _visible,
  );

  @override
  void initState() {
    super.initState();
    _visibleClock.addStatusListener((status) {
      if (status == AnimationStatus.completed) _leave();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery is not readable in initState, so the first play starts here.
    if (!_screen._started) {
      _screen._started = true;
      _start();
    }
  }

  @override
  void dispose() {
    _screen.onDelete();
    _visibleClock.dispose();
    _presence.dispose();
    _lottie.dispose();
    super.dispose();
  }

  /// Called by [AddToCartFeedback.show] when the overlay is already visible.
  void restart({required bool success}) {
    _screen.change(() => _screen._success = success);
    _start();
  }

  void _start() {
    _presence.forward(); // Also cancels a fade-out that is in progress.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!_screen._success) {
      _lottie.stop();
    } else if (reduceMotion) {
      _lottie.value = _restFrame; // gold circle + navy check, no motion
    } else {
      _lottie.forward(from: 0); // plays once from the start
    }
    _visibleClock
      ..duration = _screen._success && reduceMotion ? _reducedHold : _visible
      ..forward(from: 0);
  }

  void _leave() {
    if (!mounted) return;
    _presence.reverse().whenCompleteOrCancel(() {
      // A restart during the fade-out cancels it; only a finished fade
      // removes the overlay.
      if (mounted && _presence.isDismissed) widget.onDone();
    });
  }

  void _onLoaded(LottieComposition composition) {
    if (composition.duration == _lottie.duration) return;
    _lottie.duration = composition.duration;
    // Keep playing from the start with the real length.
    if (_lottie.isAnimating) _lottie.forward(from: 0);
  }

  Widget _buildView(BuildContext context) {
    final message = _screen._success
        ? AddToCartFeedback.successMessage
        : AddToCartFeedback.failureMessage;
    return IgnorePointer(
      child: FadeTransition(
        opacity: _presence,
        child: ColoredBox(
          key: const ValueKey('add-to-cart-dim'),
          color: HomeAppColors.navy.withValues(alpha: .6),
          child: Material(
            type: MaterialType.transparency,
            child: Center(
              child: Column(
                key: const ValueKey('add-to-cart-feedback'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 160,
                    child: _screen._success
                        ? Lottie.asset(
                            AddToCartFeedback.asset,
                            key: const ValueKey('add-to-cart-lottie'),
                            controller: _lottie,
                            width: 160,
                            height: 160,
                            repeat: false,
                            onLoaded: _onLoaded,
                            // Missing/broken asset: a plain check instead.
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  LucideIcons.checkCircle,
                                  size: 64,
                                  color: HomeAppColors.white,
                                ),
                          )
                        : const Center(
                            child: Icon(
                              LucideIcons.alertCircle,
                              key: ValueKey('add-to-cart-failure-icon'),
                              size: 64,
                              color: HomeAppColors.white,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: InterTypography.text(
                      color: HomeAppColors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
