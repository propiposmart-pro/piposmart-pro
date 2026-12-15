part of '../analisa_omset_screen.dart';

class _TrendChart extends StatelessWidget {
  final List<AnalisaOmsetItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  const _TrendChart({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  static const _chartHeight = 150.0;

  @override
  Widget build(BuildContext context) {
    // Dari bulan terlama (kiri) ke terbaru (kanan).
    final ordered = items.reversed.toList();
    final values = ordered.map((e) => e.totalOmset).toList();
    final selOrdered = items.length - 1 - selected;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D1B2A4A),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: _chartHeight,
            child: LayoutBuilder(
              builder: (context, c) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  final n = values.length;
                  if (n <= 1) return;
                  final idx = (d.localPosition.dx / c.maxWidth * (n - 1))
                      .round()
                      .clamp(0, n - 1);
                  onSelect(items.length - 1 - idx);
                },
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(items.first.periode),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 750),
                  curve: Curves.easeOutCubic,
                  builder: (context, t, _) => CustomPaint(
                    size: Size(c.maxWidth, _chartHeight),
                    painter: _TrendPainter(
                      values: values,
                      selected: selOrdered,
                      color: AppPalette.primary,
                      progress: t,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var k = 0; k < ordered.length; k++)
                Expanded(
                  child: Text(
                    _shortMonth(ordered[k].periode),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      color: k == selOrdered
                          ? AppPalette.primary
                          : AppPalette.muted,
                      fontSize: 10,
                      fontWeight: k == selOrdered ? AppFont.w800 : AppFont.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> values;
  final int selected;
  final Color color;
  final double progress; // 0 → 1, untuk animasi masuk grafik

  _TrendPainter({
    required this.values,
    required this.selected,
    required this.color,
    this.progress = 1,
  });

  static String _compact(double v) {
    if (v >= 1000000) return 'Rp${(v / 1000000).toStringAsFixed(1)}jt';
    if (v >= 1000) return 'Rp${(v / 1000).round()}rb';
    return 'Rp${v.round()}';
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n == 0) return;
    final maxV = values.fold<double>(0, (m, v) => v > m ? v : m);
    const top = 24.0;
    final h = size.height - top;

    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final x = n == 1 ? size.width / 2 : size.width * i / (n - 1);
      final ratio = (maxV == 0 ? 0.0 : values[i] / maxV) * progress;
      pts.add(Offset(x, top + h - ratio * h));
    }

    // Garis bantu horizontal.
    final grid = Paint()
      ..color = const Color(0xFFF1F3F7)
      ..strokeWidth = 1;
    for (var g = 0; g <= 3; g++) {
      final y = top + h * g / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Satu bulan saja: garis tidak terbentuk, jadi tampilkan batang tunggal.
    if (n == 1) {
      final p0 = pts.first;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(p0.dx - 22, p0.dy, p0.dx + 22, size.height),
        const Radius.circular(12),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, color.withValues(alpha: 0.25)],
          ).createShader(rect.outerRect),
      );
      canvas.drawCircle(p0, 6, Paint()..color = color);
      canvas.drawCircle(p0, 3, Paint()..color = Colors.white);
      final tp1 = TextPainter(
        text: TextSpan(
          text: _compact(values[selected]),
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: AppFont.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp1.paint(canvas, Offset(p0.dx - tp1.width / 2, p0.dy - tp1.height - 10));
      return;
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < n; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final mx = (p0.dx + p1.dx) / 2;
      path.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
    }

    // Area di bawah garis.
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );

    for (var i = 0; i < n; i++) {
      final isSel = i == selected;
      if (isSel) {
        canvas.drawCircle(pts[i], 6, Paint()..color = color);
        canvas.drawCircle(pts[i], 3, Paint()..color = Colors.white);
      } else {
        canvas.drawCircle(pts[i], 4, Paint()..color = Colors.white);
        canvas.drawCircle(
          pts[i],
          4,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }

    // Label nilai untuk titik terpilih.
    final tp = TextPainter(
      text: TextSpan(
        text: _compact(values[selected]),
        style: TextStyle(color: color, fontSize: 11, fontWeight: AppFont.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final sp = pts[selected];
    final dx = (sp.dx - tp.width / 2).clamp(0.0, size.width - tp.width);
    tp.paint(canvas, Offset(dx, sp.dy - tp.height - 10));
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.values != values ||
      old.selected != selected ||
      old.color != color ||
      old.progress != progress;
}
