import 'package:flutter/material.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'pengeluaran_kategori_tile.dart';
import 'laba_rugi_common.dart';

class LabaRugiExpenseSection extends StatelessWidget {
  final ProfitLossReport? report;
  final String token;
  final DateTime startDate;
  final DateTime endDate;
  const LabaRugiExpenseSection({
    super.key,
    required this.report,
    required this.token,
    required this.startDate,
    required this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    final pengeluaranList = (report?.detailPengeluaran ?? [])
        .map(
          (e) =>
              ProfitLossDetailPengeluaran.fromJson(e as Map<String, dynamic>),
        )
        .toList();
    if (pengeluaranList.isEmpty)
      return const LabaRugiEmptyCard(
        title: 'Belum ada pengeluaran',
        message:
            'Belum ada pengeluaran tercatat pada periode ini. Coba ubah periode.',
      );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: labaRugiCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          labaRugiSectionHeader(
            Icons.receipt_long_rounded,
            'Kategori Pengeluaran',
          ),
          const SizedBox(height: 4),
          ...pengeluaranList.asMap().entries.map((entry) {
            final item = entry.value;
            return PengeluaranKategoriTile(
              token: token,
              startDate: labaRugiFmt(startDate),
              endDate: labaRugiFmt(endDate),
              kategoriId: item.kategoriId,
              kategori: item.kategoriNama,
              total: item.total,
              showDivider: entry.key < pengeluaranList.length - 1,
            );
          }),
        ],
      ),
    );
  }
}
