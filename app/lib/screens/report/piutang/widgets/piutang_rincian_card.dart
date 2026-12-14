import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'piutang_common.dart';
import 'piutang_ring_painter.dart';

class PiutangRincianCard extends StatelessWidget {
  final double tempo;
  final double belum;
  final int tempoCount;
  final int belumCount;
  const PiutangRincianCard(
    this.tempo,
    this.belum,
    this.tempoCount,
    this.belumCount, {
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final total = tempo + belum;
    final pTempo = total <= 0 ? 0.0 : tempo / total;
    final pBelum = total <= 0 ? 0.0 : belum / total;
    const orange = Color(0xFFFF8A1F);

    Widget ring(double p, Color c, String label, int n) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: piutangShadow,
        ),
        child: Column(
          children: [
            SizedBox(
              width: 92,
              height: 92,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: p),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CustomPaint(
                  painter: PiutangRingPainter(v, c),
                  child: Center(
                    child: Text(
                      '${(v * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontWeight: AppFont.w700,
                  fontSize: 13,
                  color: AppPalette.ink,
                ),
              ),
            ),
            Text(
              '$n pelanggan',
              style: const TextStyle(fontSize: 11, color: AppPalette.muted),
            ),
          ],
        ),
      ),
    );

    Widget tile(String label, String value, IconData icon, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: piutangShadow,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: c),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppPalette.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.pie_chart_rounded,
                size: 16,
                color: AppPalette.primary,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Rincian',
              style: TextStyle(
                fontSize: 16,
                fontWeight: AppFont.w800,
                color: AppPalette.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            ring(pTempo, AppPalette.danger, 'Jatuh Tempo', tempoCount),
            const SizedBox(width: 12),
            ring(pBelum, orange, 'Belum Jatuh Tempo', belumCount),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            tile(
              'Jatuh Tempo',
              piutangRp.format(tempo),
              Icons.warning_amber_rounded,
              AppPalette.danger,
            ),
            const SizedBox(width: 12),
            tile(
              'Belum Jatuh Tempo',
              piutangRp.format(belum),
              Icons.schedule_rounded,
              orange,
            ),
          ],
        ),
      ],
    );
  }
}
