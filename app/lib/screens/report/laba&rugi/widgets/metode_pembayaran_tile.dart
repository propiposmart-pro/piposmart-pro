import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';

class MetodePembayaranTile extends StatelessWidget {
  final String nama;
  final double total;
  final String? logoAsset;
  final Color bgColor;
  final IconData? icon;
  final Color? iconBgColor;
  final bool showDivider;

  const MetodePembayaranTile({
    super.key,
    required this.nama,
    required this.total,
    this.logoAsset,
    this.bgColor = const Color(0xFFF0F0F0),
    this.icon,
    this.iconBgColor,
    this.showDivider = true,
  });

  String _formatRupiah(double value) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(value);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 0),
          child: Row(
            children: [
              _buildIconWidget(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w600,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatRupiah(total),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF00A651),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(height: 1, color: Colors.grey.shade100, indent: 54),
      ],
    );
  }

  // Ikon tanpa kartu latar: logo langsung ditampilkan dengan ukuran seragam.
  Widget _buildIconWidget() {
    const iconSize = 37.0;

    if (logoAsset != null && logoAsset!.isNotEmpty) {
      return Container(
        alignment: Alignment.center,
        width: iconSize,
        height: iconSize,
        child: Image.asset(
          logoAsset!,
          width: PaymentAssetUtil.displaySize(logoAsset!, iconSize),
          height: PaymentAssetUtil.displaySize(logoAsset!, iconSize),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.payment, size: 18, color: Colors.black54),
        ),
      );
    }

    if (icon != null) {
      return SizedBox(
        width: iconSize,
        height: iconSize,
        child: Icon(icon!, size: 18, color: iconBgColor ?? Colors.black54),
      );
    }

    return const SizedBox(
      width: iconSize,
      height: iconSize,
      child: Icon(Icons.payment, size: 18, color: Colors.black54),
    );
  }
}
