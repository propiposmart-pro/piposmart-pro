import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/core/utils/payment_icon_helper.dart';
import 'package:piposmart_pro/screens/report/pendapatan/widgets/pendapatan_common.dart';

class PendapatanBreakdownItem extends StatelessWidget {
  final String dateStr;
  final IncomeBreakdown item;
  final bool isLast;
  const PendapatanBreakdownItem(
    this.dateStr,
    this.item,
    this.isLast, {
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final kategori = pendapatanDetectKategori(item.nama);
    final displayName = pendapatanResolveDisplayName(item.nama, kategori);
    final assetPath = pendapatanResolveAsset(item.nama, kategori);

    // Parse the date part (yyyy-MM-dd)
    final datePart = dateStr.length >= 10 ? dateStr.substring(0, 10) : dateStr;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final token = context.read<AuthProvider>().token ?? '';
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LaporanPendapatanDetailScreen(
                metodeNama: item.nama,
                startDate: datePart,
                endDate: datePart,
                token: token,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Column(
            children: [
              Row(
                children: [
                  // Ikon tanpa kartu latar, ukuran seragam dengan laporan lain.
                  Container(
                    alignment: Alignment.center,
                    width: 37,
                    height: 37,
                    child: Image.asset(
                      assetPath,
                      width: PaymentAssetUtil.displaySize(assetPath, 37),
                      height: PaymentAssetUtil.displaySize(assetPath, 37),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(
                        PaymentIconHelper.getFallbackIcon(kategori),
                        size: 18,
                        color: Colors.black26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Text(
                    pendapatanRp.format(item.nominal),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w800,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              if (!isLast)
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: Divider(height: 1, color: Color(0xFFF8F8F8)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
