import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'piutang_common.dart';

class PiutangEmptyState extends StatelessWidget {
  const PiutangEmptyState({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 24, bottom: 96),
    child: EmptyStateWidget.laporan(
      icon: Icons.request_quote_outlined,
      imagePath: EmptyArt.wallet,
      title: 'Tidak ada data piutang',
      message: 'Coba ubah tanggal atau filter',
      imageWidth: 170,
    ),
  );
}
