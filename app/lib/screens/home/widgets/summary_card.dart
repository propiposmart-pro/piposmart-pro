import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/widgets/app_asset_image.dart';
import '../../../shared/widgets/currency_formatter.dart';
import '../../../shared/widgets/info_dialog.dart';

const _salesIcon = 'assets/asset_piposmartPro/icons/icon_wallet.webp';

/// Ringkasan hari ini di beranda: penjualan, pendapatan bersih dan kotor.
///
/// - Penjualan: nilai pesanan yang masuk hari ini (`penjualan`).
/// - Pendapatan kotor: uang yang diterima hari ini (`pendapatan_hari_ini`).
/// - Pendapatan bersih: pendapatan kotor dikurangi pengeluaran hari ini.
class SummaryCard extends StatefulWidget {
  final VoidCallback? onOpenSummary;
  const SummaryCard({super.key, this.onOpenSummary});

  @override
  State<SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<SummaryCard> {
  bool _hidden = true;
  static const _hiddenPreferenceKey = 'home_summary_nominal_hidden';

  @override
  void initState() {
    super.initState();
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _hidden = preferences.getBool(_hiddenPreferenceKey) ?? true;
    });
  }

  Future<void> _toggleHidden() async {
    final nextValue = !_hidden;
    setState(() => _hidden = nextValue);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_hiddenPreferenceKey, nextValue);
  }

  void _explain(String title, String body) =>
      showInfoDialog(context, title: title, message: body);

  num _num(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

  @override
  Widget build(BuildContext context) {
    final summary = context.watch<AppProvider>().summaryData;
    final canRead = context.watch<AuthProvider>().canReadHomeSummary;

    final sales = _num(summary?['penjualan']);
    final expenses = _num(summary?['pengeluaran']);
    final gross = _num(summary?['pendapatan_hari_ini']);
    // Nota yang dibatalkan sudah tidak ikut pendapatan kotor di server,
    // jadi pembatalan tidak dikurangkan lagi dari pendapatan bersih.
    final net = gross - expenses;
    final netChange = _num(summary?['perubahan_pendapatan_bersih']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const AppAssetImage(_salesIcon, fit: BoxFit.contain),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Penjualan Hari Ini',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w600,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: _toggleHidden,
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            _hidden
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 17,
                            color: AppPalette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Nominal langsung di bawah judul, sejajar dengan teksnya.
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: _Amount(
                          value: sales,
                          hidden: _hidden,
                          canRead: canRead,
                          color: AppPalette.ink,
                          fontSize: 19,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (widget.onOpenSummary != null)
              InkWell(
                onTap: widget.onOpenSummary,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.only(left: 8, top: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ringkasan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w600,
                          color: AppPalette.primary,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.north_east_rounded,
                        size: 14,
                        color: AppPalette.primary,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'Pendapatan Bersih',
                value: net,
                // Minus = rugi (merah), untung = hijau.
                color: net < 0 ? AppPalette.danger : const Color(0xFF15803D),
                icon: Icons.savings_rounded,
                tint: const [Color(0xFFF0FDF4), Color(0xFFDCFCE7)],
                iconColor: const Color(0xFF16A34A),
                hidden: _hidden,
                canRead: canRead,
                comparison: netChange,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricTile(
                label: 'Pendapatan Kotor',
                value: gross,
                color: const Color(0xFF1D4ED8),
                icon: Icons.shopping_cart_rounded,
                tint: const [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
                iconColor: const Color(0xFF2563EB),
                hidden: _hidden,
                canRead: canRead,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final num value;
  final Color color;
  final IconData icon;
  final List<Color> tint;
  final Color iconColor;
  final bool hidden;
  final bool canRead;
  final num? comparison;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.hidden,
    required this.canRead,
    this.comparison,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: tint,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: iconColor.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: iconColor.withValues(alpha: 0.18),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Amount(
            value: value,
            hidden: hidden,
            canRead: canRead,
            color: color,
            fontSize: 19,
          ),
          if (comparison != null) ...[
            const SizedBox(height: 6),
            Text(
              '${comparison! >= 0 ? '↑' : '↓'} ${comparison!.abs().toStringAsFixed(1)}% dari kemarin',
              style: TextStyle(
                fontSize: 10,
                fontWeight: AppFont.w700,
                color: comparison! >= 0
                    ? const Color(0xFF15803D)
                    : AppPalette.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  final num value;
  final bool hidden;
  final bool canRead;
  final Color color;
  final double fontSize;

  const _Amount({
    required this.value,
    required this.hidden,
    required this.canRead,
    required this.color,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final String text;
    if (!canRead) {
      text = 'Rp ...';
    } else if (hidden) {
      text = 'Rp ••••';
    } else {
      text = CurrencyFormatter.formatToRupiah(value);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: AppFont.w800,
          color: color,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}
