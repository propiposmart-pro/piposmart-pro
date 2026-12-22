import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_data.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_common.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_hero_trend.dart';

class KeuntunganHero extends StatelessWidget {
  final double value;
  final KeuntunganData data;
  final bool loading;
  final double? pct;
  const KeuntunganHero({
    required this.value,
    required this.data,
    required this.loading,
    required this.pct,
  });

  @override
  Widget build(BuildContext context) {
    final kotor = data.pendapatanKotor;
    final bersih = value < 0 ? 0.0 : value;
    final segs = <(String, double, Color)>[
      ('Bersih', bersih, Colors.white),
      ('Beban', data.bebanOperasional, const Color(0xFFFFC857)),
      ('Batal', data.pembatalan, const Color(0xFFFF9DB0)),
    ];
    final total = segs.fold<double>(0, (a, e) => a + e.$2);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppPalette.primaryDeep, AppPalette.primary],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40C91C39),
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Watermark ikon, rata tengah tinggi kartu.
            Positioned(
              right: 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.1,
                    child: Icon(
                      Icons.trending_up_rounded,
                      size: 110,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.savings_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          value < 0 ? 'Kerugian Bersih' : 'Pendapatan Bersih',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                      ),
                      if (pct != null) KeuntunganHeroTrend(pct: pct!),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AnimatedOpacity(
                    opacity: loading ? 0.5 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        keuntunganRp.format(value),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: AppFont.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'dari pendapatan kotor ${keuntunganRp.format(kotor)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 10,
                      child: total <= 0
                          ? Container(color: Colors.white24)
                          : Row(
                              children: [
                                for (final e in segs)
                                  if (e.$2 > 0)
                                    Expanded(
                                      flex: (e.$2 / total * 1000).round().clamp(
                                        1,
                                        1000,
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 2),
                                        color: e.$3,
                                      ),
                                    ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final e in segs)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: e.$3,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    e.$1,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                keuntunganRp.format(e.$2),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: AppFont.w700,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
