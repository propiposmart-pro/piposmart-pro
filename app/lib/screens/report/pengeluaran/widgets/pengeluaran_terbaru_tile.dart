import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

/// Satu baris di daftar "Pengeluaran Terbaru".
class PengeluaranTerbaruTile extends StatelessWidget {
  final ExpenseDetail item;
  final VoidCallback? onTap;

  const PengeluaranTerbaruTile({super.key, required this.item, this.onTap});

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final waktu = item.waktu;
    final waktuLabel = waktu == null
        ? '-'
        : DateFormat('EEEE, dd-MM-yy HH:mm', 'id_ID').format(waktu);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black.withValues(alpha: 0.04)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppPalette.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.nama.isEmpty ? '-' : item.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppPalette.ink,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      waktuLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '-${_currency.format(item.jumlah)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppPalette.danger,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
