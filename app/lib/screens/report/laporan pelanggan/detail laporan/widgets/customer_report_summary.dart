import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_filter_sheet.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_report_common.dart';

/// Header merah melengkung (periode + total penjualan) dengan kartu ringkasan
/// putih yang menumpuk di bawahnya.
class CustomerHeroCard extends StatelessWidget {
  final String periodText;
  final double total;
  final int transactions;
  final int? customers;
  final int? newCustomers;
  final String? customerName;
  final VoidCallback? onClearCustomer;
  final bool loading;

  const CustomerHeroCard({
    super.key,
    required this.periodText,
    required this.total,
    required this.transactions,
    required this.loading,
    this.customers,
    this.newCustomers,
    this.customerName,
    this.onClearCustomer,
  });

  static const double _overlap = 44;

  @override
  Widget build(BuildContext context) {
    final byCustomer = customerName != null;
    final avg = transactions == 0 ? 0.0 : total / transactions;
    final stats = <Widget>[
      _SummaryStat(
        icon: Icons.receipt_long_rounded,
        color: crBlue,
        value: loading ? '-' : '$transactions',
        label: 'Transaksi',
      ),
      if (byCustomer)
        _SummaryStat(
          icon: Icons.trending_up_rounded,
          color: crGreen,
          value: loading ? '-' : crMoney.format(avg),
          label: 'Rata-rata',
        )
      else ...[
        _SummaryStat(
          icon: Icons.groups_rounded,
          color: AppPalette.primary,
          value: loading ? '-' : '${customers ?? 0}',
          label: 'Pelanggan',
        ),
        _SummaryStat(
          icon: Icons.person_add_alt_1_rounded,
          color: crGreen,
          value: loading ? '-' : '${newCustomers ?? 0}',
          label: 'Baru',
        ),
      ],
    ];

    return Stack(
      children: [
        Positioned.fill(
          child: Column(
            children: [
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppPalette.primaryDeep, AppPalette.primary],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(32),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: _overlap),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (byCustomer && onClearCustomer != null) ...[
                    Align(
                      alignment: Alignment.center,
                      child: InkWell(
                        onTap: onClearCustomer,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 240),
                          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.person_rounded,
                                size: 14,
                                color: AppPalette.primary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  customerName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppPalette.primary,
                                    fontSize: 12,
                                    fontWeight: AppFont.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: AppPalette.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ] else
                    const SizedBox(height: 8),
                  const Text(
                    'Total Penjualan',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  loading
                      ? Container(
                          width: 170,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Text(
                            crMoney.format(total),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: AppFont.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            size: 14,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            periodText,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [for (final w in stats) Expanded(child: w)],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  const _SummaryStat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 21),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: crInk,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: crMuted, fontSize: 11.5)),
      ],
    );
  }
}

/// Pilihan cepat periode.
class CustomerQuickRangeBar extends StatelessWidget {
  final CustomerQuickRange selected;
  final ValueChanged<CustomerQuickRange> onSelected;
  final VoidCallback onCustom;

  const CustomerQuickRangeBar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onCustom,
  });

  static const _values = [
    CustomerQuickRange.today,
    CustomerQuickRange.week,
    CustomerQuickRange.month,
    CustomerQuickRange.custom,
  ];

  @override
  Widget build(BuildContext context) {
    return CrSegmented(
      labels: const ['Hari Ini', 'Minggu Ini', 'Bulan Ini', 'Kustom'],
      selectedIndex: _values.indexOf(selected),
      onChanged: (i) {
        if (_values[i] == CustomerQuickRange.custom) {
          onCustom();
        } else {
          onSelected(_values[i]);
        }
      },
    );
  }
}

/// Distribusi gender: donut di tengah, penjelasan (legenda) di bawahnya.
class CustomerGenderCard extends StatelessWidget {
  final int male;
  final int female;
  final bool loading;
  const CustomerGenderCard({
    super.key,
    required this.male,
    required this.female,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final total = male + female;
    final malePct = total == 0 ? 0 : (male * 100 / total).round();
    final femalePct = total == 0 ? 0 : 100 - malePct;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: crCardDecoration(),
      child: Column(
        children: [
          const Text(
            'Distribusi Gender',
            style: TextStyle(
              color: crInk,
              fontSize: 14,
              fontWeight: AppFont.w700,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 150,
            height: 150,
            child: CustomPaint(
              painter: _DonutPainter(
                male: loading ? 0 : male,
                female: loading ? 0 : female,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      loading ? '-' : '$total',
                      style: const TextStyle(
                        color: crInk,
                        fontSize: 26,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                    const Text(
                      'Pelanggan',
                      style: TextStyle(color: crMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _GenderLegend(
                  color: crBlue,
                  label: 'Pria',
                  percent: malePct,
                  count: male,
                ),
              ),
              Expanded(
                child: _GenderLegend(
                  color: crPink,
                  label: 'Wanita',
                  percent: femalePct,
                  count: female,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final int male;
  final int female;
  const _DonutPainter({required this.male, required this.female});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFE5E7EB);
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);

    final total = male + female;
    if (total == 0) return;
    const gap = 0.06;
    final both = male > 0 && female > 0;
    final maleSweep = math.pi * 2 * male / total - (both ? gap : 0);
    final femaleSweep = math.pi * 2 * female / total - (both ? gap : 0);
    paint.strokeCap = StrokeCap.round;
    var start = -math.pi / 2;
    if (male > 0) {
      canvas.drawArc(rect, start, maleSweep, false, paint..color = crBlue);
      start += maleSweep + (both ? gap : 0);
    }
    if (female > 0) {
      canvas.drawArc(rect, start, femaleSweep, false, paint..color = crPink);
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.male != male || old.female != female;
}

class _GenderLegend extends StatelessWidget {
  final Color color;
  final String label;
  final int percent;
  final int count;
  const _GenderLegend({
    required this.color,
    required this.label,
    required this.percent,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: const TextStyle(
                color: crInk,
                fontSize: 16,
                fontWeight: AppFont.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          '$label • $percent%',
          style: const TextStyle(color: crMuted, fontSize: 12),
        ),
      ],
    );
  }
}

/// Filter status pembayaran.
class CustomerPayStatusBar extends StatelessWidget {
  final String? selected;
  final ValueChanged<String?> onSelected;
  const CustomerPayStatusBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  static const _values = <String?>[null, 'Lunas', 'Belum Lunas'];

  @override
  Widget build(BuildContext context) {
    return CrSegmented(
      labels: const ['Semua', 'Lunas', 'Belum Lunas'],
      selectedIndex: _values.indexOf(selected),
      onChanged: (i) => onSelected(_values[i]),
    );
  }
}
