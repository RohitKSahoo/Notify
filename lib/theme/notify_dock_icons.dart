import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'notify_theme.dart';

enum NotifyDockIconType { dashboard, apps, history, settings }

/// Offset duotone icons matching the user's custom SVG style on a 48x48 grid.
class NotifyDockIcon extends StatelessWidget {
  final NotifyDockIconType type;
  final bool selected;
  final double size;

  const NotifyDockIcon({
    super.key,
    required this.type,
    required this.selected,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DockIconPainter(type: type, selected: selected),
      ),
    );
  }
}

class _DockIconPainter extends CustomPainter {
  final NotifyDockIconType type;
  final bool selected;

  _DockIconPainter({required this.type, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48.0, size.height / 48.0);

    final fillPaint = Paint()
      ..color = selected
          ? NotifyTheme.coral
          : NotifyTheme.coral.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = selected ? NotifyTheme.cream : NotifyTheme.textMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (type) {
      case NotifyDockIconType.dashboard:
        _paintDashboard(canvas, fillPaint, strokePaint);
        break;
      case NotifyDockIconType.apps:
        _paintApps(canvas, fillPaint, strokePaint);
        break;
      case NotifyDockIconType.history:
        _paintHistory(canvas, fillPaint, strokePaint);
        break;
      case NotifyDockIconType.settings:
        _paintSettings(canvas, fillPaint, strokePaint);
        break;
    }

    canvas.restore();
  }

  void _paintDashboard(Canvas canvas, Paint fillPaint, Paint strokePaint) {
    // Exact offset coral house silhouette from the user's SVG.
    final fill = Path()
      ..moveTo(45, 45)
      ..lineTo(45, 25.9)
      ..cubicTo(45, 24.1, 44.2, 22.3, 42.7, 21.2)
      ..lineTo(29.1, 10.5)
      ..cubicTo(28.7, 10.2, 28.2, 10.2, 27.9, 10.5)
      ..lineTo(14.3, 21.2)
      ..cubicTo(12.9, 22.3, 12.0, 24.1, 12.0, 25.9)
      ..lineTo(12.0, 45)
      ..cubicTo(12.0, 45.6, 12.4, 46, 13.0, 46)
      ..lineTo(44, 46)
      ..cubicTo(44.6, 46, 45, 45.6, 45, 45)
      ..close();
    canvas.drawPath(fill, fillPaint);

    // Exact foreground stroke paths from the user's SVG.
    final s1 = Path()
      ..moveTo(13.4, 13.8)
      ..lineTo(9.8, 16.7)
      ..cubicTo(8.4, 17.8, 7.5, 19.6, 7.5, 21.4)
      ..lineTo(7.5, 39.5)
      ..cubicTo(7.5, 40.6, 8.4, 41.5, 9.5, 41.5)
      ..lineTo(29.5, 41.5);
    canvas.drawPath(s1, strokePaint);

    final s2 = Path()
      ..moveTo(35, 41.5)
      ..lineTo(38.5, 41.5)
      ..cubicTo(39.6, 41.5, 40.5, 40.6, 40.5, 39.5)
      ..lineTo(40.5, 21.4)
      ..cubicTo(40.5, 19.6, 39.7, 17.8, 38.2, 16.7)
      ..lineTo(24.6, 6.0)
      ..cubicTo(24.2, 5.7, 23.7, 5.7, 23.4, 6.0)
      ..lineTo(18.8, 9.6);
    canvas.drawPath(s2, strokePaint);

    final s3 = Path()
      ..moveTo(18.5, 35.7)
      ..lineTo(18.5, 27.5)
      ..cubicTo(18.5, 26.9, 18.9, 26.5, 19.5, 26.5)
      ..lineTo(28.4, 26.5)
      ..cubicTo(29.0, 26.5, 29.4, 26.9, 29.4, 27.5)
      ..lineTo(29.4, 41.5);
    canvas.drawPath(s3, strokePaint);
  }

  void _paintApps(Canvas canvas, Paint fillPaint, Paint strokePaint) {
    // Offset coral tiles (+4.5, +4.5).
    const offsets = [
      Rect.fromLTWH(12.5, 12.5, 12, 12),
      Rect.fromLTWH(30.5, 12.5, 12, 12),
      Rect.fromLTWH(12.5, 30.5, 12, 12),
      Rect.fromLTWH(30.5, 30.5, 12, 12),
    ];
    for (final rect in offsets) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3.5)),
        fillPaint,
      );
    }

    // Crisp foreground tiles.
    const tiles = [
      Rect.fromLTWH(8, 8, 12, 12),
      Rect.fromLTWH(26, 8, 12, 12),
      Rect.fromLTWH(8, 26, 12, 12),
      Rect.fromLTWH(26, 26, 12, 12),
    ];
    for (final rect in tiles) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3.5)),
        strokePaint,
      );
    }
  }

  void _paintHistory(Canvas canvas, Paint fillPaint, Paint strokePaint) {
    // Offset coral circle.
    canvas.drawCircle(const Offset(28.5, 28.5), 15.5, fillPaint);

    // Open circular arc with counter-clockwise arrow + clock hands.
    final arcRect = Rect.fromCircle(center: const Offset(23.5, 23.5), radius: 15.0);
    canvas.drawArc(arcRect, -math.pi * 0.72, math.pi * 1.62, false, strokePaint);

    final arrow = Path()
      ..moveTo(9.5, 11.5)
      ..lineTo(10.5, 18.0)
      ..lineTo(17.0, 17.0);
    canvas.drawPath(arrow, strokePaint);

    final hands = Path()
      ..moveTo(23.5, 14.5)
      ..lineTo(23.5, 23.5)
      ..lineTo(29.5, 27.5);
    canvas.drawPath(hands, strokePaint);
  }

  void _paintSettings(Canvas canvas, Paint fillPaint, Paint strokePaint) {
    // Offset coral circles behind slider knobs.
    canvas.drawCircle(const Offset(20.5, 17.5), 4.5, fillPaint);
    canvas.drawCircle(const Offset(35.5, 28.5), 4.5, fillPaint);
    canvas.drawCircle(const Offset(22.5, 39.5), 4.5, fillPaint);

    // Top slider
    canvas.drawLine(const Offset(8, 14), const Offset(12, 14), strokePaint);
    canvas.drawCircle(const Offset(16, 14), 4, strokePaint);
    canvas.drawLine(const Offset(20, 14), const Offset(39, 14), strokePaint);

    // Middle slider
    canvas.drawLine(const Offset(8, 25), const Offset(27, 25), strokePaint);
    canvas.drawCircle(const Offset(31, 25), 4, strokePaint);
    canvas.drawLine(const Offset(35, 25), const Offset(39, 25), strokePaint);

    // Bottom slider
    canvas.drawLine(const Offset(8, 36), const Offset(14, 36), strokePaint);
    canvas.drawCircle(const Offset(18, 36), 4, strokePaint);
    canvas.drawLine(const Offset(22, 36), const Offset(39, 36), strokePaint);
  }

  @override
  bool shouldRepaint(_DockIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.selected != selected;
}
