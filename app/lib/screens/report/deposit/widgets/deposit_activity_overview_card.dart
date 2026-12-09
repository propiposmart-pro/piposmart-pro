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
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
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
          const SizedBox(height: 5),
          Text(
            balance,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: AppFont.w900,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _metric('Top up', topUp, const Color(0xFF7BE0B2)),
              const SizedBox(width: 24),
              _metric('Terpakai', usage, const Color(0xFFFFB4A9)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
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
                    fontSize: 11,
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

  Widget _metric(String label, String value, Color color) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: AppFont.w800,
          ),
        ),
      ],
    ),
  );
}
