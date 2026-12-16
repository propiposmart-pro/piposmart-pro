import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/image_picker_helper.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';

/// Pilihan foto sebelum dicuci di layar Buat Pesanan (opsional).
/// Dipakai hanya bila fitur foto cucian diaktifkan di menu Outlet.
class FotoSebelumSection extends StatelessWidget {
  const FotoSebelumSection({super.key});

  Future<void> _pick(BuildContext context) async {
    final provider = context.read<TransactionProvider>();
    final fromCamera = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    );
    if (fromCamera == null || !context.mounted) return;
    final File? file = fromCamera
        ? await ImagePickerHelper.pickImageFromCamera(context)
        : await ImagePickerHelper.pickImageFromGallery(context);
    if (file == null) return;
    provider.setPendingFotoSebelum(file);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();
    final file = provider.pendingFotoSebelum;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Foto Sebelum Dicuci',
          style: TextStyle(
            fontSize: 15,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Opsional. Foto disimpan ke pesanan setelah pesanan dibuat.',
          style: TextStyle(fontSize: 12.5, color: AppPalette.muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            GestureDetector(
              onTap: () => _pick(context),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEDEFF3)),
                ),
                clipBehavior: Clip.antiAlias,
                child: file == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: AppPalette.primary,
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Tambah foto',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      )
                    : Image.file(file, fit: BoxFit.cover),
              ),
            ),
            if (file != null) ...[
              const SizedBox(width: 12),
              TextButton(
                onPressed: () => provider.setPendingFotoSebelum(null),
                child: const Text(
                  'Hapus foto',
                  style: TextStyle(color: AppPalette.primary),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
