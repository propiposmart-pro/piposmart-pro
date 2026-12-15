import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_font.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/models/deposit_report_model.dart';

/// Kartu satu mutasi deposit pada Riwayat Transaksi Deposit.
/// Susunan: nama pelanggan + waktu, judul mutasi + badge jenis saldo,
/// lalu nilai mutasi dan saldo setelahnya.
class DepositActivityCard extends StatelessWidget {
  final DepositReportEntry entry;
  final VoidCallback? onTap;

  const DepositActivityCard({super.key, required this.entry, this.onTap});

  static final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: '',
    decimalDigits: 0,
  );

  static const _nominalBg = Color(0xFFFDE8EA);
  static const _nominalFg = Color(0xFFD62F3B);
  static const _satuanBg = Color(0xFFE6F0FF);
  static const _satuanFg = Color(0xFF2F6FD6);

  @override
  Widget build(BuildContext context) {
    final type = entry.activityType.toUpperCase();
    final isKg = entry.depositType.toUpperCase() == 'KG';
    final isTopUp = type == 'TOP_UP';
    final isRefund = type == 'REFUND';
    final isUsageReversal = type == 'USAGE_REVERSAL';
    final isCorrection = type == 'CORRECTION';

    final label = isCorrection
        ? 'Koreksi Deposit'
        : isTopUp
        ? 'Topup Deposit'
        : isRefund
        ? 'Refund Penggunaan Deposit'
        : isUsageReversal
        ? 'Pembatalan Penggunaan Deposit'
        : 'Penggunaan Deposit';

    String format(double value) => isKg
        ? '${formatCompactQuantity(value)} Kilogram'
        : _money.format(value).trim();

    final amountText = format(entry.amount);
    final saldoText = format(entry.balanceAfter);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: isTopUp || isRefund || isUsageReversal
                            ? const Color(0xFF16A765)
                            : const Color(0xFFD62F3B),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.customerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      entry.createdAt == null
                          ? '-'
                          : DateFormat(
                              'dd-MM-yyyy HH:mm:ss',
                            ).format(entry.createdAt!),
                      style: const TextStyle(
                        color: AppPalette.muted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _badge(isKg),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        amountText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                    if (entry.balanceAfter != entry.amount) ...[
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            saldoText,
                            maxLines: 1,
                            style: const TextStyle(
                              color: AppPalette.ink,
                              fontSize: 14,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Saldo Deposit',
                            style: TextStyle(
                              color: AppPalette.muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(bool isKg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: isKg ? _satuanBg : _nominalBg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      isKg ? 'Satuan' : 'Nominal',
      style: TextStyle(
        color: isKg ? _satuanFg : _nominalFg,
        fontSize: 10,
        fontWeight: AppFont.w700,
      ),
    ),
  );
}
