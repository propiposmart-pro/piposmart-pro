import 'package:flutter/material.dart';

class KeuntunganRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  KeuntunganRingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 9.0;
    final rect = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color.withValues(alpha: 0.14);
    canvas.drawArc(rect, 0, 6.2832, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -1.5708, 6.2832 * progress, false, arc);
  }

  @override
  bool shouldRepaint(KeuntunganRingPainter o) =>
      o.progress != progress || o.color != color;
}
