import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/omset/sales_export_actions.dart';
import 'package:piposmart_pro/screens/report/omset/sales_export_data.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/omset/omset_detail_page.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/omset_day_skeleton.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/omset_detail_widget.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/filter_loading_toast.dart';

/// Ringkasan penjualan satu tanggal: tab Keuangan & Transaksi, lalu tombol ke
/// Riwayat Transaksi.
class OmsetDayScreen extends StatefulWidget {
  final String dateLabel;
  final String date;
  final String token;
  final String? statusPembayaran;

  /// Rentang untuk ekspor laporan (periode aktif di layar sebelumnya).
  final String? exportStart;
  final String? exportEnd;

  const OmsetDayScreen({
    super.key,
    required this.dateLabel,
    required this.date,
    required this.token,
    this.statusPembayaran,
    this.exportStart,
    this.exportEnd,
  });

  @override
  State<OmsetDayScreen> createState() => _OmsetDayScreenState();
}

class _OmsetDayScreenState extends State<OmsetDayScreen> {
  static final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  static final _qty = NumberFormat('#,##0.##', 'id_ID');

  Map<String, dynamic>? _data;
  String? _error;
  int _tab = 0;
  OmsetFilterResult? _filter;

  Future<SalesExportData>? _exportFuture;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
    final start = widget.exportStart, end = widget.exportEnd;
    if (start != null && end != null) {
      // Data ekspor dimuat di latar belakang, jadi klik export tidak perlu
      // menunggu panggilan baru.
      _exportFuture = context.read<LaporanProvider>().getSalesExport(
        token: widget.token,
        start: start,
        end: end,
      )..ignore();
    }
  }

  /// Membuka sheet filter. Hasilnya disimpan dan ikut dipakai saat membuka
  /// Riwayat Transaksi.
  Future<void> _openFilter() async {
    final current = _filter;
    final result = await Navigator.push<OmsetFilterResult>(
      context,
      MaterialPageRoute(
        builder: (_) => OmsetFilterSheet(
          currentDate: current?.date ?? _todayStr,
          statusBayar: current?.statusBayar ?? widget.statusPembayaran ?? '',
          statusPesanan: current?.statusPesanan,
          metode: current?.metode,
          pelangganId: current?.pelangganId,
          pelangganNama: current?.pelangganNama,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _filter = result);
    final toast = showFilterLoadingToast(context);
    final startedAt = DateTime.now();
    await _load();
    final remaining = const Duration(milliseconds: 900) -
        DateTime.now().difference(startedAt);
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);
    toast.remove();
  }

  void _showExportSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _exporting,
        description: '',
        onExportPdf: () {
          Navigator.pop(sheetContext);
          _export(pdf: true);
        },
        onExportExcel: () {
          Navigator.pop(sheetContext);
          _export(pdf: false);
        },
      ),
    );
  }

  Future<void> _export({required bool pdf}) async {
    if (_exporting) return;
    final start = widget.exportStart ?? widget.date;
    final end = widget.exportEnd ?? widget.date;
    final filterLabel = widget.statusPembayaran?.trim().isNotEmpty == true
        ? widget.statusPembayaran!
        : 'Semua Status';
    setState(() => _exporting = true);
    try {
      final data =
          await (_exportFuture ??
              context.read<LaporanProvider>().getSalesExport(
                token: widget.token,
                start: start,
                end: end,
              ));
      if (!mounted) return;
      if (pdf) {
        final logo = await ReportExportService.loadLogoBytes();
        if (!mounted) return;
        await exportSalesPdf(
          context,
          data: data,
          start: start,
          end: end,
          filterLabel: filterLabel,
          logoBytes: logo,
        );
      } else {
        await exportSalesExcel(
          context,
          data: data,
          start: start,
          end: end,
          filterLabel: filterLabel,
        );
      }
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String get _todayStr => DateFormat('yyyy-MM-dd').format(DateTime.now());

  /// Tanggal yang dipakai ringkasan dan Riwayat: tanggal filter bila ada,
  /// jika tidak hari ini.
  String get _activeDate => _filter?.date ?? _todayStr;

  /// Label kartu total: tanggal yang sedang dipakai.
  String get _headerLabel {
    final parsed = DateTime.tryParse(_activeDate) ?? DateTime.now();
    return DateFormat('d MMM yyyy', 'id_ID').format(parsed);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final f = _filter;
      final statusBayar = f != null ? f.statusBayar : widget.statusPembayaran;
      // Ringkasan memakai filter yang sama dengan Riwayat Transaksi.
      final query = <String, String>{'date': _activeDate};
      void put(String key, String? value) {
        if (value != null && value.trim().isNotEmpty) query[key] = value;
      }

      put('status_pembayaran', statusBayar);
      put('status_pesanan', f?.statusPesanan);
      put('metode', f?.metode);
      put('pelanggan_id', f?.pelangganId);
      final url = Uri(
        path: ApiEndpoints.reportOmsetSummary,
        queryParameters: query,
      ).toString();
      final response = await ApiClient.getWithCache(url, token: widget.token);
      if (response.statusCode != 200) throw Exception(response.statusCode);
      final data = jsonDecode(response.body)['data'] as Map<String, dynamic>;
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) setState(() => _error = 'Ringkasan gagal dimuat');
    }
  }

  void _openHistory() {
    final laporan = context.read<LaporanProvider>();
    final f = _filter;
    final date = f?.date ?? _todayStr;
    final parsed = DateTime.tryParse(date);
    final label = parsed == null
        ? widget.dateLabel
        : DateFormat('d MMM yyyy', 'id_ID').format(parsed);
    final statusBayar = f != null ? f.statusBayar : widget.statusPembayaran;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: laporan,
          child: OmsetDetailPage(
            dateLabel: label,
            date: date,
            token: widget.token,
            statusPembayaran: (statusBayar?.trim().isEmpty ?? true)
                ? null
                : statusBayar,
            statusPesanan: f?.statusPesanan,
            metode: f?.metode,
            pelangganId: f?.pelangganId,
            pelangganNama: f?.pelangganNama,
          ),
        ),
      ),
    );
  }

  num _num(String section, String key) => (_data?[section]?[key] as num?) ?? 0;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Laporan Penjualan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _exporting ? null : _showExportSheet,
            icon: Image.asset(
              'assets/icons/ic_download_red.webp',
              width: 22,
              height: 22,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
      body: _error != null
          ? ReportErrorView(message: _error!, onRetry: _load)
          : _data == null
          ? const OmsetDaySkeleton()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                // Ruang bawah lebih besar agar kartu terakhir (Total kg)
                // tidak tertutup tombol filter melayang.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  OmsetTotalCard(
                    total: _num('keuangan', 'total_penjualan').toDouble(),
                    totalTransaksi: _num('transaksi', 'total').toInt(),
                    dateLabel: _headerLabel,
                  ),
                  const SizedBox(height: 12),
                  _tabs(),
                  const SizedBox(height: 12),
                  ...(_tab == 0 ? _finance() : _transactions()),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'omset_filter_fab',
        onPressed: _openFilter,
        backgroundColor: Colors.white,
        foregroundColor: AppPalette.ink,
        elevation: 4,
        child: const Icon(Icons.tune_rounded),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _openHistory,
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.primary,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Riwayat Transaksi'),
          ),
        ),
      ),
    );
  }

  Widget _tabs() => _card([
    Row(
      children: [
        for (final (index, label) in ['Keuangan', 'Transaksi'].indexed)
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _tab = index),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _tab == index ? AppPalette.primarySoft : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: AppFont.w700,
                    color: _tab == index
                        ? AppPalette.primary
                        : AppPalette.muted,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  ], padding: 6);

  List<Widget> _finance() {
    String money(String key) => _money.format(_num('keuangan', key));
    return [
      _card([
        _title('RINCIAN'),
        _row('Total Penjualan', money('total_penjualan')),
        _row('Total Deposit', money('total_deposit')),
        _row('Total DP', money('total_dp')),
        _row('Total Batal', money('total_batal')),
        _row('Total Diskon', money('total_diskon')),
        _row('Total Batal Lunas (Refund)', money('total_batal_lunas')),
        _row('Total Batal Belum Lunas', money('total_batal_belum_lunas')),
        const Divider(height: 24),
        _row('TOTAL PENDAPATAN KOTOR', money('pendapatan_kotor')),
        const Text(
          'Uang masuk hari ini, belum dipotong biaya operasional',
          style: TextStyle(fontSize: 11, color: AppPalette.muted),
        ),
      ]),
    ];
  }

  List<Widget> _transactions() {
    String count(String key) => '${_num('transaksi', key)} Transaksi';
    final groups = <String, List<Map>>{};
    final totals = <String, double>{};
    for (final row in (_data?['layanan'] as List? ?? const []).cast<Map>()) {
      (groups['${row['kategori']}'] ??= []).add(row);
      final unit = '${row['satuan']}'.toLowerCase();
      totals[unit] = (totals[unit] ?? 0) + (row['qty'] as num).toDouble();
    }
    return [
      _card([
        _title('RINCIAN'),
        _row('Total Transaksi', count('total')),
        _row('Transaksi Lunas', count('lunas')),
        _row('Transaksi Belum Lunas', count('belum_lunas')),
        _row('Transaksi DP', count('dp')),
        _row('Bayar Langsung', count('bayar_langsung')),
        _row('Transaksi Diskon', count('diskon')),
        _row('Batal Lunas', count('batal_lunas')),
        _row('Batal Belum Lunas', count('batal_belum_lunas')),
        _row('Transaksi Deposit', count('deposit')),
      ]),
      for (final group in groups.entries) ...[
        const SizedBox(height: 12),
        _card([
          _title(group.key.toUpperCase()),
          for (final row in group.value)
            _row(
              '${row['nama']}',
              '${_qty.format(row['qty'])} ${row['satuan']}',
            ),
        ]),
      ],
      if (totals.isNotEmpty) ...[
        const SizedBox(height: 12),
        _card([
          for (final total in totals.entries)
            _row(
              'Total ${total.key}',
              '${_qty.format(total.value)} ${total.key}',
            ),
        ]),
      ],
    ];
  }

  Widget _card(List<Widget> children, {double padding = 16}) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: AppFont.w800,
        color: AppPalette.ink,
      ),
    ),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppPalette.muted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
      ],
    ),
  );
}
