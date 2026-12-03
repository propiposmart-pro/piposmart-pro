import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';

/// Detail satu pengeluaran (struk-style): jumlah, rincian, dan foto bukti.
class PengeluaranDetailPage extends StatelessWidget {
  final ExpenseDetail item;

  const PengeluaranDetailPage({super.key, required this.item});

  static const Color _kBg = Color(0xFFFBFBFB);

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  void _showImagePreview(BuildContext context, String path) {
    final url = ApiClient.resolveImageVariantUrl(
      path,
      width: 1600,
      quality: 85,
    );
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(dialogContext),
              child: Container(
                width: double.infinity,
                height: double.infinity,
                color: Colors.black.withValues(alpha: 0.9),
              ),
            ),
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: AppCachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.contain,
                memCacheWidth: 1600,
                maxWidthDiskCache: 1600,
                errorWidget: const Icon(
                  Icons.broken_image,
                  color: Colors.white,
                  size: 50,
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 32,
                ),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final waktu = item.waktu;
    final waktuLabel = waktu == null
        ? '-'
        : DateFormat('dd MMM yyyy HH:mm', 'id_ID').format(waktu);
    final keterangan = item.keterangan?.trim() ?? '';
    final showKeterangan =
        keterangan.isNotEmpty && keterangan != item.nama.trim();

    return AppScaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.black87,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detail Pengeluaran',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 16,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              decoration: _cardDecoration(),
              child: Column(
                children: [
                  const Text(
                    'Jumlah Pengeluaran',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppPalette.muted,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '-${_currency.format(item.jumlah)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      color: AppPalette.danger,
                      fontWeight: AppFont.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 1, color: Color(0xFFEDEFF3)),
                  const SizedBox(height: 8),
                  _DetailRow(label: 'No Ref', value: item.id),
                  _DetailRow(
                    label: 'Nama Pengeluaran',
                    value: item.nama.isEmpty ? '-' : item.nama,
                  ),
                  _DetailRow(label: 'Tanggal dan Waktu', value: waktuLabel),
                  _DetailRow(
                    label: 'Kategori',
                    valueWidget: _CategoryChip(
                      label: item.kategoriNama.isEmpty
                          ? 'Umum'
                          : item.kategoriNama,
                    ),
                  ),
                  if (showKeterangan)
                    _DetailRow(label: 'Keterangan', value: keterangan),
                  _DetailRow(label: 'Diinput Oleh', value: item.penginputLabel),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Foto Pengeluaran',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppPalette.ink,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (item.bukti.isEmpty)
                    const _NoPhoto()
                  else
                    _PhotoThumbnail(
                      path: item.bukti.first,
                      onTap: () => _showImagePreview(context, item.bukti.first),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: Colors.black.withValues(alpha: 0.04)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.02),
        blurRadius: 10,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? valueWidget;

  const _DetailRow({required this.label, this.value, this.valueWidget})
    : assert(value != null || valueWidget != null);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child:
                  valueWidget ??
                  Text(
                    value!,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.ink,
                      fontWeight: AppFont.w700,
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;

  const _CategoryChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          color: AppPalette.primary,
          fontWeight: AppFont.w800,
        ),
      ),
    );
  }
}

class _PhotoThumbnail extends StatelessWidget {
  final String path;
  final VoidCallback onTap;

  const _PhotoThumbnail({required this.path, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final url = ApiClient.resolveImageVariantUrl(path, width: 720);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppCachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                memCacheWidth: 720,
                maxWidthDiskCache: 720,
                errorWidget: const Center(
                  child: Icon(Icons.broken_image, color: AppPalette.muted),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.zoom_in_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: AppPalette.muted,
            size: 30,
          ),
          SizedBox(height: 8),
          Text(
            'Tidak ada foto pengeluaran',
            style: TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
        ],
      ),
    );
  }
}
