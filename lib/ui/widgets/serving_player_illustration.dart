import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Vector illustration of a volleyball player jumping and serving a ball.
/// Rendered only inside the team card that currently owns the serve.
class ServingPlayerIllustration extends StatelessWidget {
  const ServingPlayerIllustration({
    super.key,
    required this.color,
    this.size = 112,
    this.opacity = 0.22,
    this.flipHorizontally = false,
  });

  final Color color;
  final double size;
  final double opacity;
  final bool flipHorizontally;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(flipHorizontally ? -1.0 : 1.0, 1.0, 1.0),
          child: CustomPaint(
            size: Size.square(size),
            painter: _ServingPlayerPainter(color: color),
          ),
        ),
      ),
    );
  }
}

class _ServingPlayerPainter extends CustomPainter {
  const _ServingPlayerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Motion arc trail behind the ball & serving hand
    strokePaint.strokeWidth = 2.4 * s;
    final arcPath = Path()
      ..moveTo(56 * s, 26 * s)
      ..quadraticBezierTo(68 * s, 14 * s, 80 * s, 18 * s);
    canvas.drawPath(arcPath, strokePaint..color = color.withValues(alpha: 0.65));

    final arcPath2 = Path()
      ..moveTo(52 * s, 32 * s)
      ..quadraticBezierTo(62 * s, 22 * s, 72 * s, 24 * s);
    canvas.drawPath(arcPath2, strokePaint..strokeWidth = 1.6 * s..color = color.withValues(alpha: 0.45));

    // Volleyball being struck (top-right)
    const ballCenter = Offset(82 * 1.0, 21 * 1.0);
    final scaledBall = Offset(ballCenter.dx * s, ballCenter.dy * s);
    final ballRadius = 8.5 * s;
    strokePaint
      ..color = color
      ..strokeWidth = 2.0 * s;
    canvas.drawCircle(scaledBall, ballRadius, fillPaint..color = color.withValues(alpha: 0.85));
    canvas.drawCircle(
      scaledBall,
      ballRadius,
      strokePaint..color = color.withValues(alpha: 0.95),
    );
    // Volleyball seam arcs
    final seamPaint = Paint()
      ..color = const Color(0xFF0A1222).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * s
      ..isAntiAlias = true;
    canvas.drawArc(
      Rect.fromCircle(center: scaledBall, radius: ballRadius * 0.78),
      -math.pi * 0.7,
      math.pi * 1.1,
      false,
      seamPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: scaledBall, radius: ballRadius * 0.6),
      math.pi * 0.15,
      math.pi * 0.95,
      false,
      seamPaint,
    );

    // Player head
    fillPaint.color = color;
    canvas.drawCircle(Offset(44 * s, 28 * s), 7.2 * s, fillPaint);

    // Torso (athletic leaning serve silhouette)
    final torso = Path()
      ..moveTo(41 * s, 36 * s)
      ..quadraticBezierTo(52 * s, 40 * s, 54 * s, 48 * s)
      ..lineTo(44 * s, 63 * s)
      ..lineTo(31 * s, 59 * s)
      ..quadraticBezierTo(34 * s, 46 * s, 41 * s, 36 * s)
      ..close();
    canvas.drawPath(torso, fillPaint);

    // Serving right arm raised overhead reaching toward the volleyball
    strokePaint
      ..color = color
      ..strokeWidth = 6.2 * s;
    final serveArm = Path()
      ..moveTo(49 * s, 40 * s)
      ..quadraticBezierTo(60 * s, 29 * s, 72 * s, 22 * s);
    canvas.drawPath(serveArm, strokePaint);

    // Non-serving left arm pulling back for balance
    strokePaint.strokeWidth = 5.4 * s;
    final balanceArm = Path()
      ..moveTo(36 * s, 42 * s)
      ..lineTo(24 * s, 49 * s)
      ..lineTo(18 * s, 40 * s);
    canvas.drawPath(balanceArm, strokePaint);

    // Forward jumping leg
    strokePaint.strokeWidth = 6.8 * s;
    final frontLeg = Path()
      ..moveTo(43 * s, 61 * s)
      ..lineTo(54 * s, 74 * s)
      ..lineTo(49 * s, 89 * s);
    canvas.drawPath(frontLeg, strokePaint);

    // Trailing bent leg
    final backLeg = Path()
      ..moveTo(34 * s, 59 * s)
      ..lineTo(25 * s, 72 * s)
      ..lineTo(14 * s, 79 * s);
    canvas.drawPath(backLeg, strokePaint);

    // Subtle jump speed lines underneath player
    strokePaint
      ..strokeWidth = 1.6 * s
      ..color = color.withValues(alpha: 0.45);
    canvas.drawLine(Offset(28 * s, 88 * s), Offset(18 * s, 93 * s), strokePaint);
    canvas.drawLine(Offset(38 * s, 92 * s), Offset(31 * s, 96 * s), strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ServingPlayerPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
