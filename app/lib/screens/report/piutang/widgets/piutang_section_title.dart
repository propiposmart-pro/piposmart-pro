import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';

class PiutangSectionTitle extends StatelessWidget {
  const PiutangSectionTitle({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Expanded(
        child: Text(
          'Piutang Terbaru',
          style: TextStyle(
            fontSize: 16,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
      ),
    ],
  );
}
