import 'dart:typed_data';
import 'package:piposmart_pro/core/theme/app_font.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/core/utils/user_friendly_error.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_common.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_row.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_section.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

class CustomerTransactionDetailScreen extends StatefulWidget {
  final TopCustomerItem customer;
  final DateTime startDate;
  final DateTime endDate;

  const CustomerTransactionDetailScreen({
    super.key,
    required this.customer,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<CustomerTransactionDetailScreen> createState() =>
      _CustomerTransactionDetailScreenState();
}

class _CustomerTransactionDetailScreenState
    extends State<CustomerTransactionDetailScreen> {
  List<OmsetDetail> _transactions = [];
  bool _isLoading = true;
  bool _isExporting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchTransactions();
    });
  }

  Future<void> _fetchTransactions() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = context.read<AuthProvider>().token ?? '';
      final provider = context.read<LaporanProvider>();

      // Filter berdasarkan ID pelanggan (bukan pencarian nama), agar tidak
      // ikut menarik transaksi pelanggan lain yang namanya mirip.
      // Fallback ke pencarian nama hanya bila ID tidak tersedia (data lama).
      final customerId = widget.customer.id.trim();
      await provider.fetchAllTransactions(
        token,
        startDate: DateFormat('yyyy-MM-dd').format(widget.startDate),
        endDate: DateFormat('yyyy-MM-dd').format(widget.endDate),
        customerId: customerId.isNotEmpty ? customerId : null,
        search: customerId.isEmpty ? widget.customer.nama : null,
      );

      // Muat SELURUH halaman agar daftar & total tidak terpotong di 20 baris.
      await provider.completeExportPages('transaksi');

      if (!mounted) return;
      setState(() {
        _transactions = provider.allTransactions
            .where((trx) => !_isCancelled(trx.statusOrder))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = userFriendlyError(e);
        _isLoading = false;
      });
    }
  }

  bool _isCancelled(String status) {
    return status.trim().toLowerCase() == 'batal';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'lunas':
        return const Color(0xFF4CAF50);
      case 'belum lunas':
      case 'belum_lunas':
        return AppPalette.primary;
      default:
        return AppPalette.warning;
    }
  }

  String _formatPeriod() {
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    String fmt(DateTime dt) => '${dt.day} ${bulan[dt.month - 1]} ${dt.year}';
    return '${fmt(widget.startDate)} s/d ${fmt(widget.endDate)}';
  }

  Future<void> _showExportSheet() async {
    if (blockExportIfExpired(context)) return;
    if (_transactions.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada transaksi untuk diunduh',
        isError: true,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description:
            'Download riwayat transaksi ${widget.customer.nama} pada periode aktif.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportPdf();
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportExcel();
        },
      ),
    );
  }

  ReportPdfDocument _buildExportDocument(Uint8List? logoBytes) {
    final totalOrder = _transactions.length;
    final totalNominal = _transactions.fold<double>(
      0,
      (sum, trx) => sum + trx.totalHarga,
    );
    final customer = widget.customer;
    final phone = customer.noHp.isNotEmpty ? customer.noHp : '-';

    return ReportPdfDocument(
      title: 'Transaksi Pelanggan',
      subtitle:
          'Riwayat transaksi ${ReportExportBuilder.sanitizeText(customer.nama, fallback: 'Tanpa Nama')} ($phone).',
      periodLabel: _formatPeriod(),
      rangeLabel: ReportExportBuilder.formatDateRange(
        widget.startDate,
        widget.endDate,
      ),
      filterLabel: ReportExportBuilder.sanitizeText(
        customer.nama,
        fallback: 'Tanpa Nama',
      ),
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: '$totalOrder',
      primaryCaption: 'Jumlah transaksi pada periode aktif',
      metrics: [
        ReportPdfMetric(
          title: 'Total Order',
          value: '$totalOrder order',
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Nilai Transaksi',
          value: ReportExportBuilder.formatRupiah(totalNominal),
          background: PdfColor.fromHex('#F5F8FF'),
          accent: PdfColor.fromHex('#3B82F6'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Riwayat Transaksi',
          subtitle: 'Daftar transaksi pelanggan pada periode aktif.',
          headers: const [
            'No Nota',
            'Masuk',
            'Est Selesai',
            'Status Bayar',
            'Total',
          ],
          rows: _transactions
              .map(
                (trx) => [
                  trx.nomorNota,
                  trx.tanggalMasuk,
                  trx.tanggalSelesai,
                  trx.statusPembayaran,
                  ReportExportBuilder.formatRupiah(trx.totalHarga),
                ],
              )
              .toList(),
        ),
      ],
      logoBytes: logoBytes,
    );
  }

  String _exportFileName(String ext) {
    final safeName = ReportExportBuilder.sanitizeText(
      widget.customer.nama,
      fallback: 'pelanggan',
    ).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return 'transaksi_${safeName}_${ReportExportBuilder.formatFileDate(widget.startDate)}_sd_${ReportExportBuilder.formatFileDate(widget.endDate)}.$ext';
  }

  Future<void> _exportPdf() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = _buildExportDocument(logoBytes);
      if (!mounted) return;
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName: _exportFileName('pdf'),
        shareTitle: 'Transaksi ${widget.customer.nama} ${_formatPeriod()}',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final document = _buildExportDocument(null);
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName: _exportFileName('xlsx'),
        shareTitle: 'Transaksi ${widget.customer.nama} ${_formatPeriod()}',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    final displayTotalOrder = !_isLoading
        ? _transactions.length
        : customer.totalOrder;
    final displayTotalNominal = !_isLoading
        ? _transactions.fold<double>(0, (sum, trx) => sum + trx.totalHarga)
        : customer.totalNominal;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        foregroundColor: AppPalette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Transaksi Pelanggan',
          style: TextStyle(fontWeight: AppFont.w800, fontSize: 17),
        ),
        actions: [
          if (!_isLoading && _errorMessage == null && _transactions.isNotEmpty)
            IconButton(
              onPressed: _isExporting ? null : _showExportSheet,
              icon: _isExporting
                  ? const ReportExportIconSkeleton()
                  : const Icon(
                      Icons.description_outlined,
                      color: AppPalette.primary,
                    ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _buildBody(customer, displayTotalOrder, displayTotalNominal),
    );
  }

  Widget _buildBody(
    TopCustomerItem customer,
    int displayTotalOrder,
    double displayTotalNominal,
  ) {
    if (_isLoading) return const ReportTransactionListSkeleton();
    if (_errorMessage != null) {
      return ReportErrorView(
        message: _errorMessage!,
        onRetry: _fetchTransactions,
        color: AppPalette.primary,
      );
    }
    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: _fetchTransactions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _buildProfileCard(customer, displayTotalOrder, displayTotalNominal),
          const SizedBox(height: 18),
          if (_transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  'Belum ada transaksi',
                  style: TextStyle(color: AppPalette.muted, fontSize: 13),
                ),
              ),
            )
          else ...[
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Riwayat Transaksi',
                style: TextStyle(
                  fontWeight: AppFont.w800,
                  fontSize: 14.5,
                  color: AppPalette.ink,
                ),
              ),
            ),
            for (final trx in _transactions)
              _TransactionSection(
                trx: trx,
                statusColor: _statusColor(trx.statusPembayaran),
                onTap: () {
                  final transactionId = trx.id.trim().isNotEmpty
                      ? trx.id
                      : trx.nomorNota;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          DetailPesananScreen(transactionId: transactionId),
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileCard(
    TopCustomerItem customer,
    int displayTotalOrder,
    double displayTotalNominal,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: keuntunganCardDecoration(),
      child: Row(
        children: [
          ClipOval(
            child: Image.asset(
              customerAvatarAsset(customer.jenisKelamin),
              width: 48,
              height: 48,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: AppFont.w800,
                    fontSize: 15.5,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  customer.noHp.isNotEmpty ? customer.noHp : '-',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$displayTotalOrder order',
                style: const TextStyle(fontSize: 11.5, color: AppPalette.muted),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  keuntunganRp.format(displayTotalNominal),
                  maxLines: 1,
                  style: const TextStyle(
                    fontWeight: AppFont.w800,
                    fontSize: 16,
                    color: AppPalette.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TransactionSection extends StatelessWidget {
  final OmsetDetail trx;
  final Color statusColor;
  final VoidCallback onTap;

  const _TransactionSection({
    required this.trx,
    required this.statusColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final metode = (trx.metodePembayaran ?? '').trim();
    final hasDp =
        trx.statusPembayaran.toLowerCase() == 'belum lunas' && trx.dpAmount > 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: KeuntunganSection(
          title: trx.nomorNota,
          subtitle: trx.namaPelanggan.isNotEmpty
              ? trx.namaPelanggan
              : 'Tanpa Nama',
          icon: Icons.receipt_long_rounded,
          color: statusColor,
          rows: [
            KeuntunganRow(
              'Total',
              keuntunganRp.format(trx.totalHarga),
              bold: true,
            ),
            KeuntunganRow('Status', trx.statusPembayaran),
            KeuntunganRow('Metode', metode.isEmpty ? '-' : metode),
            KeuntunganRow('Masuk', trx.tanggalMasuk),
            KeuntunganRow('Est. selesai', trx.tanggalSelesai),
            if (hasDp)
              KeuntunganRow('Sudah DP', keuntunganRp.format(trx.dpAmount)),
          ],
        ),
      ),
    );
  }
}
