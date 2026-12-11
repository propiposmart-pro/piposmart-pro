import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Header putih halaman inventory (gaya Piposmart): back, judul kiri, aksi.
class InventoryPageHeader extends StatelessWidget {
  const InventoryPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppPalette.ink,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppPalette.muted,
                  ),
                ),
            ],
          ),
        ),
        ...actions,
      ],
    ),
  );
}

/// Bayangan kartu putih gaya Piposmart (dipakai menggantikan garis tepi).
const kPipoCardShadow = [
  BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 2)),
];
