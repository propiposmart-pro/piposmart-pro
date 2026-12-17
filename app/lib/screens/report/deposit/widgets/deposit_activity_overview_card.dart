import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class DepositActivityOverviewCard extends StatelessWidget {
  final String balance;
  final String topUp;
  final String usage;
  final String period;
  final VoidCallback onSummary;

  const DepositActivityOverviewCard({
    super.key,
    required this.balance,
    required this.topUp,
    required this.usage,
    required this.period,
    required this.onSummary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppPalette.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Saldo deposit saat ini',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              InkWell(
                onTap: onSummary,
                borderRadius: BorderRadius.circular(20),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.insights_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _amount(balance, big: true),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _statTile('Top up', topUp, const Color(0xFF7BE0B2)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statTile('Terpakai', usage, const Color(0xFFFFB4A9)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  period,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Rupiah dan satuan (kg) dalam satu baris teks, satuan lebih kecil.
  Widget _amount(
    String value, {
    required bool big,
    Color color = Colors.white,
  }) {
    final parts = value.replaceAll('Kilogram', 'Kg').split(' + ');
    final rupiah = parts.first;
    final satuan = parts.length > 1 ? parts.sublist(1).join(' + ') : null;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: rupiah,
            style: TextStyle(
              color: color,
              fontSize: big ? 26 : 15,
              fontWeight: AppFont.w900,
              letterSpacing: big ? -.4 : 0,
            ),
          ),
          if (satuan != null)
            TextSpan(
              text: '  + $satuan',
              style: TextStyle(
                color: big ? Colors.white : color,
                fontSize: big ? 15 : 12,
                fontWeight: AppFont.w700,
              ),
            ),
        ],
      ),
    );
  }

  /// Isi kotak: rupiah di baris pertama, kg di baris kedua (tidak dipotong).
  Widget _tileValue(String value, Color color) {
    final parts = value.replaceAll('Kilogram', 'Kg').split(' + ');
    final rupiah = parts.first;
    final satuan = parts.length > 1 ? parts.sublist(1).join(' + ') : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rupiah,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: AppFont.w900,
          ),
        ),
        if (satuan != null)
          Text(
            '+ $satuan',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: AppFont.w700,
            ),
          ),
      ],
    );
  }

  Widget _statTile(String label, String value, Color color) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 4),
        _tileValue(value, color),
      ],
    ),
  );
}
