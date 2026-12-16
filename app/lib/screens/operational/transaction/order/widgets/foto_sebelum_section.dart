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
    final fromCamera = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih sumber foto',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 12),
              _SourceTile(
                icon: Icons.photo_camera_outlined,
                label: 'Kamera',
                onTap: () => Navigator.pop(ctx, true),
              ),
              _SourceTile(
                icon: Icons.photo_library_outlined,
                label: 'Galeri',
                onTap: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDEFF3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.photo_camera_outlined,
                  color: AppPalette.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Foto Sebelum Dicuci',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: AppFont.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        _OptionalBadge(),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Column(
            children: [
              GestureDetector(
                onTap: () => _pick(context),
                child: Container(
                  width: double.infinity,
                  height: 116,
                  decoration: BoxDecoration(
                    color: file == null
                        ? AppPalette.primarySoft.withValues(alpha: 0.5)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppPalette.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: file == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: AppPalette.primary,
                              size: 26,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Tambah foto',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: AppFont.w700,
                                color: AppPalette.primary,
                              ),
                            ),
                          ],
                        )
                      : Image.file(file, fit: BoxFit.cover),
                ),
              ),
              if (file != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Foto siap diunggah',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppPalette.primary,
                            side: const BorderSide(
                              color: AppPalette.primary,
                              width: 1.5,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => provider.setPendingFotoSebelum(null),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Hapus foto',
                            style: TextStyle(fontWeight: AppFont.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _OptionalBadge extends StatelessWidget {
  const _OptionalBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'Opsional',
        style: TextStyle(
          fontSize: 10,
          fontWeight: AppFont.w700,
          color: AppPalette.muted,
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SourceTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppPalette.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
