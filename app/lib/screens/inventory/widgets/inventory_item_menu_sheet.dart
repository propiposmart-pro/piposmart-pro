import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Sheet "Kelola Item": Sesuaikan Stok, Detail Item, Edit Item, Hapus Item.
/// Mengembalikan 'adjust', 'detail', 'edit', 'delete', atau null.
Future<String?> showKelolaItemSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE1E6),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Text(
                    'Kelola Item',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF1F2933),
                    ),
                  ),
                ),
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(ctx),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE9ECEF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close_rounded, size: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'Pilih menu pengelolaan data item',
              style: TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
            const SizedBox(height: 14),
            _kelolaItemOption(
              ctx,
              'adjust',
              Icons.inventory_outlined,
              const Color(0xFFD3F9E0),
              const Color(0xFF1E9E4A),
              'Sesuaikan Stok',
              'Tambah dan kurangi jumlah stok',
            ),
            _kelolaItemOption(
              ctx,
              'detail',
              Icons.remove_red_eye_outlined,
              const Color(0xFFFFD9DE),
              AppPalette.danger,
              'Detail Item',
              'Lihat informasi lengkap item',
            ),
            _kelolaItemOption(
              ctx,
              'edit',
              Icons.edit_outlined,
              const Color(0xFFFFF3BF),
              const Color(0xFFB08800),
              'Edit Item',
              'Ubah informasi item',
            ),
            Center(
              child: TextButton.icon(
                onPressed: () => Navigator.pop(ctx, 'delete'),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppPalette.danger,
                ),
                label: const Text(
                  'Hapus Item',
                  style: TextStyle(color: AppPalette.danger),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _kelolaItemOption(
  BuildContext ctx,
  String value,
  IconData icon,
  Color bg,
  Color fg,
  String title,
  String subtitle,
) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Material(
    color: const Color(0xFFF5F6F8),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.pop(ctx, value),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 21, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF1F2933),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppPalette.muted),
          ],
        ),
      ),
    ),
  ),
);
