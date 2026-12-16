import 'dart:math' as math;

import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../routes/app_routes.dart';

/// Full institutional Navy Blue splash screen with a 4-stage choreography:
/// 1. Logo fades in and floats into the center
/// 2. Logo slides smoothly to the left
/// 3. Brand wordmark flips in on the right side
/// 4. Institutional gold loading spinner fades in and rotates
class CampusHubIntroScreen extends StatefulWidget {
  const CampusHubIntroScreen({
    super.key,
    this.onFinished,
    this.autoNavigate = false,
  });

  final VoidCallback? onFinished;
  final bool autoNavigate;

  static const Color primaryNavy = Color(0xFF1A1851);
  static const Color campusGold = Color(0xFFFCB315);

  @override
  State<CampusHubIntroScreen> createState() => _CampusHubIntroScreenState();
}

typedef SplashScreen = CampusHubIntroScreen;

class _CampusHubIntroScreenState extends State<CampusHubIntroScreen>
    with TickerProviderStateMixin {
  static const double _logoSize = 72;
  static const double _lockupGap = 14;
  static const double _wordmarkSlotWidth = 204;

  late final AnimationController _controller;
  late final AnimationController _spinnerController;

  /// Stage 1: Logo stays face-on while floating up to center.
  late final Animation<double> _logoFade;
  late final Animation<double> _logoFloatY;
  late final Animation<double> _logoScale;

  /// Stage 2: Logo slides from dead-center to the left lockup position.
  late final Animation<double> _logoSlideProgress;

  /// Stage 3: Wordmark flips in on the right side.
  late final Animation<double> _textFade;
  late final Animation<double> _textFlip;

  /// Stage 4: Loading spinner fades in and rotates smoothly.
  late final Animation<double> _spinnerFade;
  late final Animation<double> _spinnerIntroSpin;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _spinnerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.16, curve: Curves.easeOut),
      ),
    );

    _logoFloatY = Tween<double>(begin: 48.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOutCubic),
      ),
    );

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOutBack),
      ),
    );

    _logoSlideProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.35, 0.56, curve: Curves.easeInOutCubic),
      ),
    );

    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.52, 0.66, curve: Curves.easeOut),
      ),
    );

    _textFlip = Tween<double>(begin: -math.pi / 2, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.52, 0.74, curve: Curves.easeOutCubic),
      ),
    );

    _spinnerFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.70, 0.84, curve: Curves.easeOut),
      ),
    );

    _spinnerIntroSpin = Tween<double>(begin: 0.0, end: math.pi * 2.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.70, 1.0, curve: Curves.linear),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if ((widget.onFinished != null || widget.autoNavigate) && mounted) {
          _spinnerController.repeat();
        }
        if (widget.onFinished != null) {
          widget.onFinished!();
        } else if (widget.autoNavigate && mounted) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        }
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _spinnerController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Distance needed so the logo sits dead-center before sliding left.
    const centerShiftX = (_wordmarkSlotWidth + _lockupGap) / 2;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: CampusHubIntroScreen.primaryNavy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CampusHubIntroScreen.primaryNavy,
        body: Center(
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _spinnerController]),
            builder: (context, _) {
              final slideOffsetX =
                  centerShiftX * (1.0 - _logoSlideProgress.value);

              final textMatrix = Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY(_textFlip.value);

              final spinnerAngle =
                  _spinnerIntroSpin.value +
                  (_spinnerController.value * math.pi * 2.0);

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: _logoSize + _lockupGap + _wordmarkSlotWidth,
                        height: _logoSize + 12,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Transform.translate(
                              offset: Offset(slideOffsetX, _logoFloatY.value),
                              child: Opacity(
                                opacity: _logoFade.value.clamp(0.0, 1.0),
                                child: Transform.scale(
                                  scale: _logoScale.value,
                                  child: Image.asset(
                                    'assets/img/logo_dark.png',
                                    width: _logoSize,
                                    height: _logoSize,
                                    fit: BoxFit.contain,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const Icon(
                                              Icons.school_outlined,
                                              color: Colors.white,
                                              size: 56,
                                            ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: _lockupGap),
                            SizedBox(
                              width: _wordmarkSlotWidth,
                              child: Opacity(
                                opacity: _textFade.value.clamp(0.0, 1.0),
                                child: Transform(
                                  key: const ValueKey('splash-wordmark-flip'),
                                  alignment: Alignment.centerLeft,
                                  transform: textMatrix,
                                  child: RichText(
                                    softWrap: false,
                                    maxLines: 1,
                                    overflow: TextOverflow.visible,
                                    text: const TextSpan(
                                      style: TextStyle(
                                        fontFamily: AppTypography.family,
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: 'Campus',
                                          style: TextStyle(
                                            color:
                                                CampusHubIntroScreen.campusGold,
                                          ),
                                        ),
                                        TextSpan(
                                          text: 'Hub',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 36),
                    Opacity(
                      opacity: _spinnerFade.value.clamp(0.0, 1.0),
                      child: Transform.rotate(
                        angle: spinnerAngle,
                        child: const SizedBox(
                          key: ValueKey('splash-loading-spinner'),
                          width: 28,
                          height: 28,
                          child: CustomPaint(painter: _SplashSpinnerPainter()),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SplashSpinnerPainter extends CustomPainter {
  const _SplashSpinnerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.8;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final arcPaint = Paint()
      ..color = CampusHubIntroScreen.campusGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 0.85,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
