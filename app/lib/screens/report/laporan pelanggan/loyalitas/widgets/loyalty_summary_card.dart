import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

import 'loyalty_format.dart';

/// Kartu ringkasan: jumlah pelanggan, transaksi, dan total nominal.
class LoyaltySummaryCard extends StatelessWidget {
  final TopCustomerPodiumData? data;

  const LoyaltySummaryCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 15, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x121B2A4A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -15,
            bottom: -15,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.06,
                child: Icon(
                  Icons.workspace_premium_rounded,
                  size: 140,
                  color: AppPalette.primary,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppPalette.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'RINGKASAN PERFORMA',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: AppFont.w800,
                      letterSpacing: 1.1,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _StatColumn(
                      label: 'Pelanggan',
                      value: '${data?.totalCustomers ?? 0}',
                      color: AppPalette.primary,
                      align: CrossAxisAlignment.center,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      width: 1,
                      height: 54,
                      child: ColoredBox(color: Color(0xFFF1F2F6)),
                    ),
                  ),
                  Expanded(
                    child: _StatColumn(
                      label: 'Transaksi',
                      value: '${data?.totalOrder ?? 0}',
                      color: const Color(0xFF3B82F6),
                      align: CrossAxisAlignment.center,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      width: 1,
                      height: 54,
                      child: ColoredBox(color: Color(0xFFF1F2F6)),
                    ),
                  ),
                  Expanded(
                    child: _StatColumn(
                      label: 'Total Nominal',
                      value: loyaltyRupiah.format(data?.totalNominal ?? 0),
                      color: const Color(0xFF10B981),
                      align: CrossAxisAlignment.center,
                      compact: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final CrossAxisAlignment align;
  final bool compact;

  const _StatColumn({
    required this.label,
    required this.value,
    required this.color,
    this.align = CrossAxisAlignment.start,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        SizedBox(
          height: 20,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 12,
                color: AppPalette.muted,
                fontWeight: AppFont.w500,
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 34,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: compact ? 18 : 28,
                fontWeight: AppFont.w800,
                color: color,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
