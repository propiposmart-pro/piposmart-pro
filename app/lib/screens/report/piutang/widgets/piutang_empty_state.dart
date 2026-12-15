import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';

class PiutangEmptyState extends StatelessWidget {
  const PiutangEmptyState({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 24, bottom: 96),
    child: EmptyStateWidget.laporan(
      imagePath: 'assets/no-data/empty_piutang_mascot.webp',
      title: 'Tidak ada data piutang',
      message: 'Coba ubah tanggal atau filter',
      imageWidth: 170,
    ),
  );
}
