import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/report/laba&rugi/filter_laporan_labarugi.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'package:piposmart_pro/core/utils/payment_colors.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'metode_pembayaran_tile.dart';
import 'pengeluaran_kategori_tile.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'laba_rugi_common.dart';

class LabaRugiDailyChart extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const LabaRugiDailyChart({super.key, required this.rows});

  /// Grafik batang Pendapatan vs Pengeluaran per hari (maks. 14 hari terakhir).
  @override
  Widget build(BuildContext context) {
    final data = rows.reversed.toList();
    final shown = data.length > 14 ? data.sublist(data.length - 14) : data;
    double maxY = 0;
    for (final r in shown) {
      final i = (r['income'] ?? 0).toDouble();
      final e = (r['expense'] ?? 0).toDouble();
      if (i > maxY) maxY = i;
      if (e > maxY) maxY = e;
    }
    if (maxY <= 0) maxY = 1;
    final compact = NumberFormat.compact(locale: 'id_ID');

    String dayLabel(int i) {
      try {
        final d = DateTime.parse(shown[i]['date'].toString().split('T').first);
        return DateFormat('dd/MM').format(d);
      } catch (_) {
        return '';
      }
    }

    Widget dot(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(t, style: const TextStyle(fontSize: 11, color: AppPalette.muted)),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: labaRugiCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: labaRugiSectionHeader(
                  Icons.show_chart_rounded,
                  'Tren Harian',
                ),
              ),
              dot(labaRugiGreen, 'Pendapatan'),
              const SizedBox(width: 10),
              dot(AppPalette.danger, 'Pengeluaran'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: BarChart(
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              BarChartData(
                maxY: maxY * 1.15,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY * 1.15 / 4,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: Color(0xFFF1F2F6), strokeWidth: 1),
                ),
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      interval: maxY * 1.15 / 4,
                      getTitlesWidget: (v, meta) => Text(
                        v == 0 ? '0' : compact.format(v),
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AppPalette.muted,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= shown.length) {
                          return const SizedBox.shrink();
                        }
                        // Jarangkan label bila hari terlalu banyak.
                        if (shown.length > 7 && i.isOdd) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            dayLabel(i),
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppPalette.muted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < shown.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(
                          toY: (shown[i]['income'] ?? 0).toDouble(),
                          color: labaRugiGreen,
                          width: shown.length > 7 ? 5 : 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: (shown[i]['expense'] ?? 0).toDouble(),
                          color: AppPalette.danger,
                          width: shown.length > 7 ? 5 : 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
