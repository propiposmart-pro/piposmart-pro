import 'package:flutter/material.dart';

class PiutangRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  PiutangRingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 9.0;
    final rect = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(
      rect,
      0,
      6.2832,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = color.withValues(alpha: 0.14),
    );
    canvas.drawArc(
      rect,
      -1.5708,
      6.2832 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(PiutangRingPainter o) =>
      o.progress != progress || o.color != color;
}
