import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Ringkasan kembalian setelah pembayaran tunai. Dibuat sebagai kartu bawah
/// yang rapi: total, uang diterima, lalu kembalian yang menonjol.
class ChangeMoneyModal extends StatelessWidget {
  final double cashReceived;
  final double totalAmount;
  final VoidCallback onConfirm;

  const ChangeMoneyModal({
    super.key,
    required this.cashReceived,
    required this.totalAmount,
    required this.onConfirm,
  });

  static const _green = Color(0xFF16A34A);
  static const _muted = Color(0xFF8D807A);

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp',
      decimalDigits: 0,
    );
    final change = cashReceived - totalAmount;
    final hasChange = change > 0;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.payments_rounded,
                    color: _green,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Pembayaran tunai',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF0FDF4), Color(0xFFDCFCE7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  const Text(
                    'KEMBALIAN',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: AppFont.w700,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      fmt.format(hasChange ? change : 0),
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: AppFont.w900,
                        color: hasChange ? _green : AppPalette.ink,
                      ),
                    ),
                  ),
                  if (!hasChange) ...[
                    const SizedBox(height: 4),
                    const Text(
                      'Uang pas, tidak ada kembalian',
                      style: TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            _row('Total tagihan', fmt.format(totalAmount)),
            const SizedBox(height: 8),
            _row('Uang diterima', fmt.format(cashReceived)),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () {
                  onConfirm();
                  Navigator.of(context).pop(true);
                },
                icon: const Icon(Icons.check_rounded, size: 20),
                label: const Text(
                  'Selesai',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: _muted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
      ],
    );
  }
}
