import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// lib/screens/operational/pengeluaran/pengeluaran_item_detail_screen.dart

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/operational/pengeluaran/pengeluaran_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/api_client.dart';
import '../../../../data/models/pengeluaran_model.dart';
import '../../../../core/utils/expense_ref.dart';
import '../../../../providers/pengeluaran_provider.dart';
import '../../../../providers/payroll_provider.dart';
import '../../../../providers/auth_provider.dart';
import '../../../../shared/widgets/app_cached_network_image.dart';
import '../../../../shared/widgets/currency_formatter.dart';
import '../../../../shared/widgets/custom_toast.dart';

class PengeluaranItemDetailScreen extends StatelessWidget {
  final Pengeluaran item;

  const PengeluaranItemDetailScreen({super.key, required this.item});

  static const _primary = AppPalette.primary;
  static const _ink = AppPalette.ink;
  static const _muted = AppPalette.muted;
  static const _surface = AppPalette.surface;

  void _showImagePreview(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: double.infinity,
                height: double.infinity,
                color: Colors.black.withValues(alpha: 0.9),
              ),
            ),
            InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4.0,
              child: AppCachedNetworkImage(
                imageUrl: ApiClient.resolveImageVariantUrl(
                  imageUrl,
                  width: 1600,
                  quality: 85,
                ),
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
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final currentItem = context
        .watch<PengeluaranProvider>()
        .expenses
        .firstWhere((e) => e.id == item.id, orElse: () => item);
    final date = DateFormat(
      'dd MMM yyyy, HH:mm',
      'id',
    ).format(currentItem.tanggal.toLocal());
    final qty = currentItem.kuantitas > 0
        ? '${currentItem.kuantitas == currentItem.kuantitas.roundToDouble() ? currentItem.kuantitas.toInt() : currentItem.kuantitas} ${currentItem.satuan}'
              .trim()
        : '-';
    final note = currentItem.judul.trim().isNotEmpty
        ? currentItem.keterangan
        : '';
    return AppScaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left, size: 30),
          color: _ink,
        ),
        title: const Text(
          'Detail Pengeluaran',
          style: TextStyle(fontSize: 17, fontWeight: AppFont.w700, color: _ink),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          color: Colors.white,
          child: currentItem.isPayrollSource
              ? SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/pegawai-gaji'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.payments_rounded, size: 20),
                    label: const Text('Buka Penggajian'),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: FilledButton(
                          onPressed: () {
                            if (!auth.hasAccess('pengeluaran', 'delete')) {
                              CustomToast.show(
                                context,
                                message: 'Akses ditolak. Hanya Admin/Owner.',
                                isError: true,
                              );
                              return;
                            }
                            _confirmDelete(context, currentItem);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: _primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Hapus',
                            style: TextStyle(fontWeight: AppFont.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () {
                            if (!auth.hasAccess('pengeluaran', 'update')) {
                              CustomToast.show(
                                context,
                                message: 'Akses ditolak. Hubungi Admin.',
                                isError: true,
                              );
                              return;
                            }
                            HapticFeedback.lightImpact();
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PengeluaranFormScreen(item: currentItem),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _ink,
                            side: const BorderSide(color: Color(0xFFD5DAE0)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Edit',
                            style: TextStyle(fontWeight: AppFont.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: Text(
                    'Jumlah Pengeluaran',
                    style: TextStyle(fontSize: 12.5, color: _muted),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    '-${CurrencyFormatter.formatToRupiah(currentItem.total)}',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: AppFont.w800,
                      color: _ink,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFEDEFF2)),
                const SizedBox(height: 6),
                _row('No Ref', shortExpenseRef(currentItem.id)),
                _row('Nama Pengeluaran', currentItem.nama),
                _row('Tanggal dan Waktu', date),
                _row(
                  'Kategori',
                  '',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      currentItem.isPayrollSource
                          ? 'Payroll'
                          : currentItem.kategoriNama,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w700,
                        color: _primary,
                      ),
                    ),
                  ),
                ),
                _row('Jumlah Pengeluaran', qty),
                _row(
                  'Metode Pembayaran',
                  currentItem.metodeBayar.isEmpty
                      ? '-'
                      : currentItem.metodeBayar,
                ),
                _row('Keterangan', note.trim().isEmpty ? '-' : note),
                _row('Dicatat oleh', currentItem.userUpdateNama),
                const SizedBox(height: 10),
                const Text(
                  'Foto Pengeluaran',
                  style: TextStyle(fontSize: 12.5, color: _muted),
                ),
                const SizedBox(height: 8),
                if (currentItem.bukti.isEmpty && currentItem.isPayrollSource)
                  _buildPayrollSlipAttachment(context, currentItem)
                else if (currentItem.bukti.isEmpty)
                  _buildNoImage()
                else
                  _buildCompactThumbnail(context, currentItem.bukti.first),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: _muted),
          ),
        ),
        Expanded(
          flex: 6,
          child: Align(
            alignment: Alignment.centerRight,
            child:
                trailing ??
                Text(
                  value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFont.w600,
                    color: _ink,
                  ),
                ),
          ),
        ),
      ],
    ),
  );

  Future<void> _confirmDelete(
    BuildContext context,
    Pengeluaran currentItem,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: AppPalette.danger,
              ),
              const SizedBox(height: 10),
              const Text(
                'Apakah Anda yakin untuk menghapus pengeluaran ini?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, fontWeight: AppFont.w600),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _ink,
                        side: const BorderSide(color: Color(0xFFD5DAE0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Batalkan'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: _primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Iya'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (yes != true || !context.mounted) return;
    final res = await context.read<PengeluaranProvider>().deleteExpense(
      currentItem.id,
    );
    if (!context.mounted) return;
    if (res['success'] == true) {
      CustomToast.show(context, message: 'Pengeluaran dihapus');
      Navigator.pop(context, true);
    } else {
      CustomToast.show(
        context,
        message: res['message']?.toString() ?? 'Gagal menghapus',
        isError: true,
      );
    }
  }

  Widget _buildCompactThumbnail(BuildContext context, String path) {
    final String imageUrl = ApiClient.resolveImageVariantUrl(path, width: 720);
    final String previewUrl = ApiClient.resolveImageVariantUrl(
      path,
      width: 1600,
      quality: 85,
    );

    return GestureDetector(
      onTap: () => _showImagePreview(context, previewUrl),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF304050).withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 1.18,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppCachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 720,
                  maxWidthDiskCache: 720,
                  errorWidget: Container(
                    color: _surface,
                    child: const Center(
                      child: Icon(Icons.broken_image, color: _muted),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 28, 14, 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.zoom_in_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          "Ketuk untuk melihat bukti",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: AppFont.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoImage() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEFF3F8)),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey,
            size: 32,
          ),
          SizedBox(height: 10),
          Text(
            "Tidak ada lampiran bukti",
            style: TextStyle(
              color: _muted,
              fontSize: 12,
              fontWeight: AppFont.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPayrollSlipAttachment(
    BuildContext context,
    Pengeluaran expense,
  ) {
    return FutureBuilder<Map<String, dynamic>>(
      future: context.read<PayrollProvider>().fetchItemDetail(expense.sourceId),
      builder: (context, snapshot) {
        final detail = snapshot.data?['success'] == true
            ? Map<String, dynamic>.from(snapshot.data?['data'] as Map)
            : <String, dynamic>{};
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final base = PayrollProvider.toNum(detail['base_amount']).toDouble();
        final bonus = PayrollProvider.toNum(detail['bonus_amount']).toDouble();
        final deduction = PayrollProvider.toNum(
          detail['deduction_amount'],
        ).toDouble();
        final net = PayrollProvider.toNum(detail['net_amount']) == 0
            ? expense.total
            : PayrollProvider.toNum(detail['net_amount']).toDouble();
        return _buildInlineSlip(detail, expense, base, bonus, deduction, net);
      },
    );
  }

  Widget _buildInlineSlip(
    Map<String, dynamic> detail,
    Pengeluaran expense,
    double base,
    double bonus,
    double deduction,
    double net,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFE1D7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Slip Gaji ${detail['pegawai_nama'] ?? ''}'.trim(),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
              const Icon(
                Icons.verified_rounded,
                size: 18,
                color: AppPalette.success,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total gaji bersih',
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                  fontWeight: AppFont.w700,
                ),
              ),
              Text(
                CurrencyFormatter.formatToRupiah(net),
                style: const TextStyle(
                  color: AppPalette.success,
                  fontSize: 16,
                  fontWeight: AppFont.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _slipLine('Gaji pokok', CurrencyFormatter.formatToRupiah(base)),
          _slipLine(
            'Hadir / Alfa',
            '${detail['work_days'] ?? 0} hari / ${detail['alfa_days'] ?? 0} hari',
          ),
          _slipLine('Bonus & lembur', CurrencyFormatter.formatToRupiah(bonus)),
          _slipLine(
            'Potongan',
            '- ${CurrencyFormatter.formatToRupiah(deduction)}',
          ),
          const SizedBox(height: 6),
          Text(
            'Dibayar ${DateFormat('dd MMM yyyy, HH:mm', 'id').format(expense.createdAt.toLocal())}',
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _slipLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
        Text(
          value,
          style: const TextStyle(
            color: _ink,
            fontSize: 11,
            fontWeight: AppFont.w700,
          ),
        ),
      ],
    ),
  );
}
