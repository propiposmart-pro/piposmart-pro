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
import 'package:piposmart_pro/screens/report/omset/widgets/omset_day_sections.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_filter_action.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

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
  int? _errorStatus;
  bool _isLoading = false;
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
          currentEndDate: current?.endDate ?? _todayStr,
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
    await _load();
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

  /// Akhir rentang yang dipakai ringkasan dan Riwayat (sama dengan awal bila satu hari).
  String get _activeEndDate => _filter?.endDate ?? _activeDate;

  /// Label kartu total: tanggal yang sedang dipakai.
  String get _headerLabel {
    final fmt = DateFormat('d MMM yyyy', 'id_ID');
    final start = DateTime.tryParse(_activeDate) ?? DateTime.now();
    final end = DateTime.tryParse(_activeEndDate) ?? start;
    return start == end
        ? fmt.format(start)
        : '${fmt.format(start)} - ${fmt.format(end)}';
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _errorStatus = null;
      _isLoading = true;
    });
    try {
      final f = _filter;
      final statusBayar = f != null ? f.statusBayar : widget.statusPembayaran;
      // Ringkasan memakai filter yang sama dengan Riwayat Transaksi.
      final query = <String, String>{
        'date': _activeDate,
        'end_date': _activeEndDate,
      };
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
      if (response.statusCode != 200) {
        _errorStatus = response.statusCode;
        throw Exception(response.statusCode);
      }
      final data = jsonDecode(response.body)['data'] as Map<String, dynamic>;
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) setState(() => _error = 'Ringkasan gagal dimuat');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildLockedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.lock_rounded,
                size: 38,
                color: AppPalette.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Ringkasan terkunci',
              style: TextStyle(
                color: AppPalette.ink,
                fontSize: 17,
                fontWeight: AppFont.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Akun Anda belum punya izin untuk melihat ringkasan penjualan ini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppPalette.muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF0E4E7)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppPalette.primary,
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Dibutuhkan izin: Laporan · Lihat Penjualan',
                      style: TextStyle(
                        color: AppPalette.ink,
                        fontSize: 12,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Minta pemilik outlet mengaktifkan akses ini untuk role Anda.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppPalette.muted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Cek lagi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPalette.primary,
                side: BorderSide(
                  color: AppPalette.primary.withValues(alpha: 0.4),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
            endDate: f?.endDate,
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
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: _pageBg,
        foregroundColor: AppPalette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 28),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Laporan Penjualan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        actions: [
          ReportFilterAction(onPressed: _openFilter, active: _filter != null),
          IconButton(
            onPressed: _exporting ? null : _showExportSheet,
            icon: const Icon(
              Icons.description_outlined,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _errorStatus == 403
          ? _buildLockedView()
          : _error != null
          ? ReportErrorView(message: _error!, onRetry: _load)
          : _isLoading || _data == null
          ? const OmsetDaySkeleton()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                children: [
                  _hero(),
                  const SizedBox(height: 14),
                  _tabs(),
                  const SizedBox(height: 14),
                  ...(_tab == 0 ? _finance() : _transactions()),
                ],
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _openHistory,
            icon: const Icon(Icons.receipt_long_rounded, size: 20),
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.primary,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            label: const Text(
              'Riwayat Transaksi',
              style: TextStyle(fontWeight: AppFont.w700, fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }

  static const _pageBg = Color(0xFFF6F7FB);

  static BoxDecoration _cardDeco() => omsetDayCardDecoration();

  Widget _hero() {
    final total = _num('keuangan', 'total_penjualan').toDouble();
    final trx = _num('transaksi', 'total').toInt();
    final lunas = _num('keuangan', 'total_lunas').toDouble();
    final belum = _num('keuangan', 'total_belum_lunas').toDouble();

    Widget cell(String label, String value, IconData icon) => Expanded(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 15, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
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
        children: [
          Positioned(
            right: -15,
            bottom: -15,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.1,
                child: Icon(
                  Icons.payments_rounded,
                  size: 140,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 16, 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Penjualan',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: AppFont.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _money.format(total),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: AppFont.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.event_rounded,
                                size: 14,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _headerLabel,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: AppFont.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 78,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$trx',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: AppFont.w800,
                              color: AppPalette.primary,
                            ),
                          ),
                          const Text(
                            'Transaksi',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Garis putus-putus ala struk.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: LayoutBuilder(
                  builder: (_, c) {
                    final n = (c.maxWidth / 9).floor();
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < n; i++)
                          Container(
                            width: 5,
                            height: 1.5,
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                      ],
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                child: Row(
                  children: [
                    cell('Lunas', _money.format(lunas), Icons.check_rounded),
                    const SizedBox(width: 12),
                    cell(
                      'Belum Lunas',
                      _money.format(belum),
                      Icons.schedule_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabs() => Container(
    padding: const EdgeInsets.all(5),
    decoration: omsetDayCardDecoration(),
    child: Row(
      children: [
        for (final (index, label) in ['Keuangan', 'Transaksi'].indexed)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _tab = index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 11),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _tab == index
                      ? AppPalette.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: AppFont.w700,
                    color: _tab == index ? Colors.white : AppPalette.muted,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  List<Widget> _finance() {
    String money(String key) => _money.format(_num('keuangan', key));
    return [
      omsetDaySection(
        title: 'Pemasukan',
        icon: Icons.south_west_rounded,
        color: AppPalette.success,
        rows: [
          omsetDayRow('Total Penjualan', money('total_penjualan')),
          omsetDayRow('Total Deposit', money('total_deposit')),
          omsetDayRow('Total DP', money('total_dp')),
          omsetDayRow('Total Pelunasan', money('total_lunas')),
          omsetDayRow('Total Pendapatan Kotor', money('pendapatan_kotor')),
        ],
      ),
      omsetDaySection(
        title: 'Potongan & Pembatalan',
        icon: Icons.block_rounded,
        color: AppPalette.danger,
        rows: [
          omsetDayRow('Total Diskon', money('total_diskon')),
          omsetDayRow('Total Pembulatan', money('total_pembulatan')),
          omsetDayRow('Total Batal', money('total_batal')),
          omsetDayRow('Total Batal Lunas (Refund)', money('total_batal_lunas')),
          omsetDayRow(
            'Total Batal Belum Lunas',
            money('total_batal_belum_lunas'),
          ),
        ],
      ),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: omsetDayCardDecoration(),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppPalette.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: AppPalette.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Pendapatan Kotor',
                    style: TextStyle(fontSize: 12, color: AppPalette.muted),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      money('pendapatan_kotor'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Uang masuk hari ini, belum dipotong biaya operasional',
                    style: TextStyle(fontSize: 11, color: AppPalette.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
      _section(
        'Status Pembayaran',
        Icons.receipt_long_rounded,
        const Color(0xFF3B82F6),
        [
          _row('Total Transaksi', count('total')),
          _row('Transaksi Lunas', count('lunas')),
          _row('Transaksi Belum Lunas', count('belum_lunas')),
          _row(
            'DP (info, bukan transaksi baru)',
            '${_num('transaksi', 'dp')} nota',
          ),
          _row('Bayar Langsung', count('bayar_langsung')),
        ],
      ),
      _section(
        'Diskon, Batal & Deposit',
        Icons.sell_rounded,
        const Color(0xFFFF8A1F),
        [
          _row('Transaksi Diskon', count('diskon')),
          _row('Batal Lunas', count('batal_lunas')),
          _row('Batal Belum Lunas', count('batal_belum_lunas')),
          _row('Transaksi Deposit', count('deposit')),
        ],
      ),
      for (final group in groups.entries)
        _section(
          group.key,
          Icons.local_laundry_service_rounded,
          const Color(0xFF7C4DFF),
          [
            for (final row in group.value)
              _row(
                '${row['nama']}',
                '${_qty.format(row['qty'])} ${row['satuan']}',
              ),
          ],
        ),
      if (totals.isNotEmpty)
        _section('Total Layanan', Icons.scale_rounded, AppPalette.primary, [
          for (final total in totals.entries)
            _row(
              'Total ${total.key}',
              '${_qty.format(total.value)} ${total.key}',
            ),
        ]),
    ];
  }

  Widget _section(
    String title,
    IconData icon,
    Color color,
    List<Widget> rows,
  ) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    decoration: _cardDeco(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: AppFont.w800,
                  fontSize: 14.5,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: Color(0xFFF1F2F6)),
          rows[i],
        ],
      ],
    ),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppPalette.muted,
              fontWeight: AppFont.w500,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
      ],
    ),
  );
}
