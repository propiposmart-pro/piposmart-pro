import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/image_picker_helper.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import '../constants/app_colors.dart';

/// Foto cucian sebelum & sesudah dicuci di detail transaksi.
class FotoCucianWidget extends StatelessWidget {
  const FotoCucianWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final trx = context
        .select<TransactionProvider, (String?, String?, String?)>(
          (p) => (
            p.currentDetail?.id,
            p.currentDetail?.fotoSebelum,
            p.currentDetail?.fotoSesudah,
          ),
        );
    final id = trx.$1;
    if (id == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Foto Cucian',
            style: TextStyle(fontSize: 13, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 12),
          _PhotoTile(
            trxId: id,
            jenis: 'sebelum',
            label: 'Sebelum dicuci',
            url: trx.$2,
          ),
          const SizedBox(height: 10),
          _PhotoTile(
            trxId: id,
            jenis: 'sesudah',
            label: 'Setelah dicuci',
            url: trx.$3,
          ),
        ],
      ),
    );
  }
}

class _PhotoTile extends StatefulWidget {
  final String trxId;
  final String jenis;
  final String label;
  final String? url;

  const _PhotoTile({
    required this.trxId,
    required this.jenis,
    required this.label,
    required this.url,
  });

  @override
  State<_PhotoTile> createState() => _PhotoTileState();
}

class _PhotoTileState extends State<_PhotoTile> {
  bool _busy = false;

  String get _fullUrl => ApiClient.resolveUploadUrl(widget.url);
  String get _thumbUrl =>
      ApiClient.resolveImageVariantUrl(widget.url, width: 160);

  Future<void> _pick() async {
    final source = await showDialog<String>(
      context: context,
      builder: (ctx) => const _SourceDialog(),
    );
    if (source == null || !mounted) return;
    final File? file = source == 'camera'
        ? await ImagePickerHelper.pickImageFromCamera(context)
        : await ImagePickerHelper.pickImageFromGallery(context);
    if (file == null || !mounted) return;

    setState(() => _busy = true);
    final err = await context.read<TransactionProvider>().uploadLaundryPhoto(
      widget.trxId,
      widget.jenis,
      file,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    CustomToast.show(
      context,
      message: err ?? 'Foto ${widget.label.toLowerCase()} tersimpan',
      isError: err != null,
    );
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus foto?',
          style: TextStyle(fontSize: 16, fontWeight: AppFont.w700),
        ),
        content: Text(
          'Foto ${widget.label.toLowerCase()} akan dihapus dari transaksi ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppPalette.primary),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final err = await context.read<TransactionProvider>().deleteLaundryPhoto(
      widget.trxId,
      widget.jenis,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    CustomToast.show(
      context,
      message: err ?? 'Foto dihapus',
      isError: err != null,
    );
  }

  void _view() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: _fullUrl,
                  fit: BoxFit.contain,
                  placeholder: (_, _) => const SizedBox(
                    height: 280,
                    child: Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
                  errorWidget: (_, _, _) => const SizedBox(
                    height: 200,
                    child: Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.white,
                shape: const CircleBorder(side: BorderSide(width: 1.5)),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(ctx),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final has = widget.url != null;
    return InkWell(
      onTap: _busy ? null : (has ? _view : _pick),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBDBDBD)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 40,
                height: 40,
                child: has
                    ? CachedNetworkImage(
                        imageUrl: _thumbUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const ColoredBox(
                          color: Color(0xFFEEEEEE),
                          child: Icon(Icons.broken_image_outlined, size: 20),
                        ),
                      )
                    : const ColoredBox(
                        color: Color(0xFFEEEEEE),
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          size: 20,
                          color: Colors.black54,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _busy ? 'Memproses…' : (has ? 'Lihat foto' : 'Unggah foto'),
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: _busy ? Colors.grey : AppPalette.primary,
                      decoration: _busy ? null : TextDecoration.underline,
                      decorationColor: AppPalette.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (has) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Ganti foto',
                onPressed: _pick,
                icon: const Icon(
                  Icons.edit_rounded,
                  size: 20,
                  color: Colors.black87,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Hapus foto',
                onPressed: _delete,
                icon: const Icon(
                  Icons.delete_rounded,
                  size: 20,
                  color: Colors.black87,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SourceDialog extends StatelessWidget {
  const _SourceDialog();

  @override
  Widget build(BuildContext context) {
    Widget option(String value, IconData icon, String label, String hint) =>
        Expanded(
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE5E9EF)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.pop(context, value),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 8,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppPalette.primaryPale,
                      ),
                      child: Icon(icon, size: 22, color: AppPalette.primary),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tambah Foto Cucian',
              style: TextStyle(
                fontSize: 15,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pilih dari mana foto akan diambil',
              style: TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                option(
                  'camera',
                  Icons.photo_camera_rounded,
                  'Kamera',
                  'Ambil foto baru',
                ),
                const SizedBox(width: 12),
                option(
                  'gallery',
                  Icons.photo_library_rounded,
                  'Galeri',
                  'Pilih dari galeri',
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Batal',
                  style: TextStyle(
                    color: AppPalette.muted,
                    fontWeight: AppFont.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
