import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';

const Color labaRugiGreen = Color(0xFF16A34A);

const List<BoxShadow> labaRugiShadow = [
  BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
];

final NumberFormat labaRugiRp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String labaRugiFmt(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

BoxDecoration labaRugiCardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(22),
  boxShadow: labaRugiShadow,
);

Widget labaRugiIconChip(IconData icon) => Container(
  padding: const EdgeInsets.all(8),
  decoration: BoxDecoration(
    color: AppPalette.primarySoft,
    borderRadius: BorderRadius.circular(11),
  ),
  child: Icon(icon, size: 16, color: AppPalette.primary),
);

Widget labaRugiSectionHeader(IconData icon, String title) => Row(
  children: [
    labaRugiIconChip(icon),
    const SizedBox(width: 10),
    Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: AppFont.w800,
        color: AppPalette.ink,
      ),
    ),
  ],
);

String labaRugiResolveCategory(String nama) {
  final lower = nama.toLowerCase();

  if (lower.contains('cash')) return 'Cash';
  if (lower.contains('qris')) return 'QRIS';

  if (lower.contains('transfer') ||
      lower.contains('bank') ||
      lower.contains('bca') ||
      lower.contains('bni') ||
      lower.contains('bri') ||
      lower.contains('mandiri') ||
      lower.contains('bsi') ||
      lower.contains('cimb')) {
    return 'Transfer';
  }

  if (lower.contains('wallet') ||
      lower.contains('gopay') ||
      lower.contains('ovo') ||
      lower.contains('dana') ||
      lower.contains('shopee') ||
      lower.contains('linkaja')) {
    return 'E-Wallet';
  }

  return 'Cash';
}

class LabaRugiEmptyCard extends StatelessWidget {
  final String title;
  final String message;
  const LabaRugiEmptyCard({
    this.title = 'Belum ada data',
    this.message = 'Data belum tersedia pada periode ini',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      child: EmptyStateWidget.laporan(
        icon: Icons.bar_chart_rounded,
        layered: true,
        title: title,
        message: message,
        imageWidth: 160,
      ),
    );
  }
}
