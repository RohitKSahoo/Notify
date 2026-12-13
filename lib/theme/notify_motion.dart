import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'notify_theme.dart';

/// Smoothly animates integer transitions (e.g. diagnostics & counts).
class AnimatedCount extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final String suffix;

  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, val, _) => Text('$val$suffix', style: style),
    );
  }
}

/// Staggered fade + upward slide entrance for sections and cards.
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    final delay = Duration(milliseconds: (widget.index.clamp(0, 8)) * 45);
    if (delay == Duration.zero) {
      _ctrl.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Tactile press-scale wrapper with light haptic feedback.
class TactileTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const TactileTap({super.key, required this.child, this.onTap});

  @override
  State<TactileTap> createState() => _TactileTapState();
}

class _TactileTapState extends State<TactileTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              HapticFeedback.lightImpact();
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Dotted circular voice orb inspired by the reference radial gauge,
/// animating a live equalizer when speaking.
class VoiceWaveformOrb extends StatefulWidget {
  final bool isActive;
  final bool isPaused;
  final bool isSpeaking;
  final int primaryCount;
  final String primaryLabel;
  final double ratio;
  final double size;
  final double bloomProgress;

  const VoiceWaveformOrb({
    super.key,
    required this.isActive,
    required this.isPaused,
    required this.isSpeaking,
    required this.primaryCount,
    required this.primaryLabel,
    this.ratio = 0.0,
    this.size = 168,
    this.bloomProgress = 1.0,
  });

  @override
  State<VoiceWaveformOrb> createState() => _VoiceWaveformOrbState();
}

class _VoiceWaveformOrbState extends State<VoiceWaveformOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _DottedOrbPainter(
              progress: _ctrl.value,
              ratio: widget.ratio.clamp(0.0, 1.0),
              isActive: widget.isActive && !widget.isPaused,
              isSpeaking: widget.isSpeaking,
              bloomProgress: widget.bloomProgress.clamp(0.0, 1.0),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.isSpeaking)
                    const Icon(
                      Icons.graphic_eq_rounded,
                      color: NotifyTheme.coral,
                      size: 30,
                    )
                  else
                    AnimatedCount(
                      value: widget.primaryCount,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: NotifyTheme.textPrimary,
                        height: 1.05,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    widget.isSpeaking ? 'speaking' : widget.primaryLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: NotifyTheme.textMuted,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DottedOrbPainter extends CustomPainter {
  final double progress;
  final double ratio;
  final bool isActive;
  final bool isSpeaking;
  final double bloomProgress;

  _DottedOrbPainter({
    required this.progress,
    required this.ratio,
    required this.isActive,
    required this.isSpeaking,
    required this.bloomProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width * 0.46;
    const rings = 4;
    const segments = 32;

    final inactivePaint = Paint()
      ..color = NotifyTheme.borderDark.withValues(alpha: 0.55);

    final wavePhase = progress * 2 * math.pi;

    for (int r = 0; r < rings; r++) {
      final radius = outerRadius - r * 7.5;
      // Ripple travels outward from inner ring (r = rings - 1) to outer ring (r = 0).
      final ringIndexFromCenter = (rings - 1) - r;
      final ringStart = ringIndexFromCenter * 0.22;
      final ringReveal = ((bloomProgress - ringStart) / 0.34).clamp(0.0, 1.0);
      if (ringReveal <= 0.0) continue;

      final ringPulse = (isActive || isSpeaking)
          ? 0.5 + 0.5 * math.sin(wavePhase - ringIndexFromCenter * 1.15)
          : 0.0;

      for (int s = 0; s < segments; s++) {
        final angle = -math.pi / 2 + (s / segments) * 2 * math.pi;
        final harmonic = isSpeaking
            ? 0.5 + 0.5 * math.sin(wavePhase * 2 + s * 0.5 - ringIndexFromCenter)
            : ringPulse;
        final intensity = (isActive || isSpeaking)
            ? (0.15 + 0.85 * harmonic).clamp(0.0, 1.0)
            : 0.0;

        final waveScale = intensity > 0
            ? 0.9 + (isSpeaking ? 0.55 : 0.35) * intensity
            : 0.85;
        final dotRadius = (intensity > 0 ? 2.1 : 1.65) * waveScale * ringReveal;
        final offset = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );

        if (intensity > 0) {
          final paint = Paint()
            ..color = Color.lerp(
              NotifyTheme.borderDark,
              NotifyTheme.coral,
              intensity,
            )!.withValues(alpha: ringReveal);
          canvas.drawCircle(offset, dotRadius, paint);
        } else {
          canvas.drawCircle(
            offset,
            dotRadius,
            Paint()..color = inactivePaint.color.withValues(alpha: 0.55 * ringReveal),
          );
        }
      }
    }

    // Subtle inner dark disc
    canvas.drawCircle(
      center,
      outerRadius - rings * 7.5 - 4,
      Paint()..color = NotifyTheme.surfaceDark.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_DottedOrbPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.ratio != ratio ||
      oldDelegate.isActive != isActive ||
      oldDelegate.isSpeaking != isSpeaking ||
      oldDelegate.bloomProgress != bloomProgress;
}

/// Smooth slide + fade page route.
Route<T> notifyPageRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
