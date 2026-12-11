import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

/// Kartu insight: pelanggan dengan nominal terbesar dan porsinya.
class LoyaltyInsightCard extends StatelessWidget {
  final TopCustomerItem top;
  final double totalNominal;

  const LoyaltyInsightCard({
    super.key,
    required this.top,
    required this.totalNominal,
  });

  @override
  Widget build(BuildContext context) {
    final share = totalNominal > 0 ? top.totalNominal / totalNominal : 0.0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 15, 16, 15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFD3193F), Color(0xFFAA1232)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x261D1B20),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0x33FFFFFF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: Icon(
                Icons.workspace_premium_rounded,
                color: Colors.white,
                size: 23,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EXCLUSIVE INSIGHT',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                    letterSpacing: 0.6,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Papan Peringkat',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${top.nama} · ${top.totalOrder} transaksi · ${(share * 100).toStringAsFixed(0)}% dari total nominal',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFFEFC6CF),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
