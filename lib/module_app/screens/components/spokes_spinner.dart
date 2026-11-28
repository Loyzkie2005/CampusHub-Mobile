import 'package:flutter/material.dart';

/// The same eight-spoke, one-revolution-per-second spinner used by web login.
class SpokesSpinner extends StatefulWidget {
  const SpokesSpinner({
    super.key,
    this.size = 22,
    this.color = const Color(0xFF1A1851),
  });

  final double size;
  final Color color;

  @override
  State<SpokesSpinner> createState() => _SpokesSpinnerState();
}

class _SpokesSpinnerState extends State<SpokesSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotation;

  @override
  void initState() {
    super.initState();
    _rotation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Signing in',
    liveRegion: true,
    child: SizedBox.square(
      dimension: widget.size,
      child: RotationTransition(
        turns: _rotation,
        child: CustomPaint(painter: _SpokesPainter(color: widget.color)),
      ),
    ),
  );
}

class _SpokesPainter extends CustomPainter {
  const _SpokesPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Exact line endpoints from the supplied 24 x 24 SVG path.
    final path = Path()
      ..moveTo(12, 2)
      ..lineTo(12, 6)
      ..moveTo(16.2, 7.8)
      ..lineTo(19.1, 4.9)
      ..moveTo(18, 12)
      ..lineTo(22, 12)
      ..moveTo(16.2, 16.2)
      ..lineTo(19.1, 19.1)
      ..moveTo(12, 18)
      ..lineTo(12, 22)
      ..moveTo(4.9, 19.1)
      ..lineTo(7.8, 16.2)
      ..moveTo(2, 12)
      ..lineTo(6, 12)
      ..moveTo(4.9, 4.9)
      ..lineTo(7.8, 7.8);

    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpokesPainter oldDelegate) =>
      oldDelegate.color != color;
}
