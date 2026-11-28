import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// CampusHub success animation (navy circle, white check, navy/gold confetti). Plays once.
/// With "Remove animations" on, shows the finished frame immediately.
class SuccessBurst extends StatefulWidget {
  const SuccessBurst({
    super.key,
    this.size = 140,
    this.semanticLabel = 'Success',
    this.assetPath = asset,
  });

  final double size;
  final String semanticLabel;
  final String assetPath;

  static const asset = 'assets/animations/campushub_success_confetti.json';
  static const finishedFrame = 0.75;

  @override
  State<SuccessBurst> createState() => _SuccessBurstState();
}

class _SuccessBurstState extends State<SuccessBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_controller.duration != null &&
        reduceMotion &&
        _controller.value < SuccessBurst.finishedFrame) {
      _controller.stop();
      _controller.value = SuccessBurst.finishedFrame;
    }
    return Semantics(
      label: widget.semanticLabel,
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: Lottie.asset(
          widget.assetPath,
          controller: _controller,
          repeat: false,
          fit: BoxFit.contain,
          onLoaded: (composition) {
            _controller.duration = composition.duration;
            if (reduceMotion) {
              _controller.stop();
              _controller.value = SuccessBurst.finishedFrame;
            } else {
              _controller.forward(from: 0);
            }
          },
          errorBuilder: (_, _, _) => Center(
            child: Container(
              width: widget.size * 0.5,
              height: widget.size * 0.5,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFF1A1851),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: widget.size * 0.28,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
