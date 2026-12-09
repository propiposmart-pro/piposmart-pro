import 'dart:convert';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';

final _currFmt = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

class OmsetTransactionCard extends StatelessWidget {
  final OmsetDetail detail;

  const OmsetTransactionCard({super.key, required this.detail});

  void _openDetail(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailPesananScreen(transactionId: detail.nomorNota),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLunas = detail.statusPembayaran.toLowerCase() == 'lunas';
    const primaryColor = AppPalette.primary;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _openDetail(context),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        detail.namaPelanggan,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w900,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _currFmt.format(detail.totalHarga),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w900,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (detail.metodePembayaran != null &&
                        detail.metodePembayaran!.isNotEmpty)
                      _StatusBadge(
                        label: detail.metodePembayaran!.toUpperCase(),
                        color: const Color(0xFF3B82F6),
                        bgColor: const Color(0xFFEFF6FF),
                      ),
                    _StatusBadge(
                      label: isLunas ? 'LUNAS' : 'BELUM LUNAS',
                      color: isLunas
                          ? const Color(0xFF10B981)
                          : const Color(0xFFEF4444),
                      bgColor: isLunas
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFEF2F2),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.radio_button_unchecked_rounded,
                            size: 14,
                            color: Colors.black.withValues(alpha: 0.25),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Masuk: ${detail.tanggalMasuk}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black.withValues(alpha: 0.5),
                                fontWeight: AppFont.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 14,
                            color: Colors.black.withValues(alpha: 0.25),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Est: ${detail.tanggalSelesai}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black.withValues(alpha: 0.5),
                                fontWeight: AppFont.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF1F1F1),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      detail.nomorNota,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w800,
                        color: Colors.black.withValues(alpha: 0.3),
                        letterSpacing: 0.2,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Lihat Detail',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            color: Colors.black.withValues(alpha: 0.4),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 10,
                          color: Colors.black.withValues(alpha: 0.4),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;

  const _StatusBadge({
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 9,
        fontWeight: AppFont.w900,
        color: color,
        letterSpacing: 0.5,
      ),
    ),
  );
}
