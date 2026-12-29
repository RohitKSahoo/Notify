import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/notify_theme.dart';

/// Fullscreen animated GIF splash overlay matching the Redirect project pattern.
/// Plays once on app launch, zooms in + fades out automatically, and can be tapped to skip.
class AnimatedSplashOverlay extends StatefulWidget {
  final VoidCallback onFinish;
  final Duration duration;
  final Duration exitDuration;

  const AnimatedSplashOverlay({
    super.key,
    required this.onFinish,
    this.duration = const Duration(milliseconds: 5000),
    this.exitDuration = const Duration(milliseconds: 450),
  });

  @override
  State<AnimatedSplashOverlay> createState() => _AnimatedSplashOverlayState();
}

class _AnimatedSplashOverlayState extends State<AnimatedSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exitCtrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  bool _dismissing = false;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    _exitCtrl = AnimationController(
      vsync: this,
      duration: widget.exitDuration,
    );
    _scale = Tween<double>(begin: 1.0, end: 1.45).animate(
      CurvedAnimation(parent: _exitCtrl, curve: Curves.easeInCubic),
    );
    _opacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _exitCtrl,
        curve: const Interval(0.35, 1.0, curve: Curves.easeOut),
      ),
    );
    _autoTimer = Timer(widget.duration, _dismiss);
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _exitCtrl.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoTimer?.cancel();
    await _exitCtrl.forward();
    if (mounted) widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _dismiss,
        child: FadeTransition(
          opacity: _opacity,
          child: ColoredBox(
            color: NotifyTheme.coral,
            child: Center(
              child: ScaleTransition(
                scale: _scale,
                child: Image.asset(
                  'assets/Notify.gif',
                  width: 240,
                  height: 240,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
