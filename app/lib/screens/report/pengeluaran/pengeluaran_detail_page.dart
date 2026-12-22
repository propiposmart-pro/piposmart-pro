import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/expense_ref.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';

/// Detail satu pengeluaran (struk-style): jumlah, rincian, dan foto bukti.
class PengeluaranDetailPage extends StatelessWidget {
  final ExpenseDetail item;

  const PengeluaranDetailPage({super.key, required this.item});

  static const Color _kBg = Color(0xFFF6F7FB);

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
        backgroundColor: _kBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detail Pengeluaran',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppPalette.primaryDeep, AppPalette.primary],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40C91C39),
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    right: -14,
                    top: 44,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Icon(
                          Icons.receipt_long_rounded,
                          size: 110,
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.shopping_bag_rounded,
                            color: Colors.white70,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Jumlah Pengeluaran',
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: AppFont.w600,
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                item.kategoriNama.isEmpty
                                    ? 'Umum'
                                    : item.kategoriNama,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: AppFont.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '-${_currency.format(item.jumlah)}',
                          style: const TextStyle(
                            fontSize: 36,
                            color: Colors.white,
                            fontWeight: AppFont.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.nama.isEmpty ? '-' : item.nama,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.event_rounded,
                            size: 14,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            waktuLabel,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _CardTitle(
                    icon: Icons.description_rounded,
                    title: 'Rincian Pengeluaran',
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    icon: Icons.tag_rounded,
                    label: 'No Ref',
                    value: shortExpenseRef(item.id),
                  ),
                  _DetailRow(
                    icon: Icons.edit_note_rounded,
                    label: 'Nama Pengeluaran',
                    value: item.nama.isEmpty ? '-' : item.nama,
                  ),
                  _DetailRow(
                    icon: Icons.schedule_rounded,
                    label: 'Tanggal dan Waktu',
                    value: waktuLabel,
                  ),
                  _DetailRow(
                    icon: Icons.category_rounded,
                    label: 'Kategori',
                    valueWidget: _CategoryChip(
                      label: item.kategoriNama.isEmpty
                          ? 'Umum'
                          : item.kategoriNama,
                    ),
                  ),
                  if (showKeterangan)
                    _DetailRow(
                      icon: Icons.notes_rounded,
                      label: 'Keterangan',
                      value: keterangan,
                    ),
                  _DetailRow(
                    icon: Icons.person_rounded,
                    label: 'Diinput Oleh',
                    value: item.penginputLabel,
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _CardTitle(
                    icon: Icons.photo_camera_rounded,
                    title: 'Foto Pengeluaran',
                  ),
                  const SizedBox(height: 14),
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
    borderRadius: BorderRadius.circular(22),
    boxShadow: const [
      BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
    ],
  );
}

class _CardTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  const _CardTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: AppPalette.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 18, color: AppPalette.primary),
      ),
      const SizedBox(width: 10),
      Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          color: AppPalette.ink,
          fontWeight: AppFont.w800,
        ),
      ),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final Widget? valueWidget;
  final bool last;

  const _DetailRow({
    required this.icon,
    required this.label,
    this.value,
    this.valueWidget,
    this.last = false,
  }) : assert(value != null || valueWidget != null);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: AppPalette.muted),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppPalette.muted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: Align(
                  alignment: Alignment.centerRight,
                  child:
                      valueWidget ??
                      Text(
                        value!,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppPalette.ink,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                ),
              ),
            ],
          ),
        ),
        if (!last)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Divider(height: 1, color: Color(0xFFF1F2F6)),
          ),
      ],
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
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 11,
            color: AppPalette.primary,
            fontWeight: AppFont.w800,
          ),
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
        color: const Color(0xFFF6F7FB),
        borderRadius: BorderRadius.circular(16),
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
