import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import '../../../core/utils/report_export_builder.dart';
import '../../../core/utils/report_export_service.dart';
import '../../../shared/widgets/report_download_sheet.dart';
import '../../../shared/widgets/app_shimmer.dart';
import '../../../shared/widgets/app_page_bar.dart';
import '../../report/widgets/report_error_view.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/custom_toast.dart';
import '../../../data/models/customer_deposit_model.dart';
import '../../../data/models/customer_model.dart';
import '../../../providers/customer_deposit_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../core/theme/app_font.dart';
import '../../../core/theme/app_palette.dart';
import 'package:intl/intl.dart';
import '../../status/detail/detail_orderan_sereen.dart';
import '../../report/deposit/deposit_period_filter_sheet.dart';
import 'widgets/customer_deposit_receipt_share.dart';
import 'customer_deposit_adjustment_screen.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

part 'widgets/customer_deposit_detail_screen.dart';

class CustomerDepositHistoryScreen extends StatefulWidget {
  final Customer customer;
  const CustomerDepositHistoryScreen({super.key, required this.customer});

  @override
  State<CustomerDepositHistoryScreen> createState() => _HistoryState();
}

class _HistoryState extends State<CustomerDepositHistoryScreen> {
  int selectedTab = 0;
  static const tabs = [
    'Semua',
    'Top Up',
    'Pemakaian',
    'Koreksi',
    'Pengembalian',
  ];
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';
  DateTime _start = DateTime.now().subtract(const Duration(days: 6));
  DateTime _end = DateTime.now();
  bool _isExporting = false;
  final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchHistory();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppPageBar(
        title: 'Riwayat ${widget.customer.name}',
        exportTooltip: 'Export riwayat',
        onExport: _showExportSheet,
        isExporting: _isExporting,
      ),
      body: Consumer<CustomerDepositProvider>(
        builder: (context, provider, child) {
          if (provider.loading && !provider.hasLoaded) {
            return const _DepositHistorySkeleton();
          }
          if (provider.errorMessage != null && provider.ledger.isEmpty) {
            return ReportErrorView(
              message: provider.errorMessage!,
              onRetry: _fetchHistory,
              color: AppPalette.primary,
            );
          }
          final entries = provider.ledger
              .where(_matchesPeriod)
              .where(_matchesTab)
              .where(_matchesQuery)
              .toList();
          return Column(
            children: [
              if (provider.loading)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppPalette.primary,
                  backgroundColor: AppPalette.primaryPale,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: SizedBox(width: double.infinity, child: _periodButton()),
              ),
              _buildTabs(provider.ledger.where(_matchesPeriod).toList()),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() => _query = value);
                    _searchDebounce?.cancel();
                    _searchDebounce = Timer(
                      const Duration(milliseconds: 500),
                      () {
                        if (mounted && value.trim().isNotEmpty) {
                          _loadRemainingHistory();
                        }
                      },
                    );
                  },
                  decoration: InputDecoration(
                    hintText: 'Cari aktivitas atau petugas',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE4E9EE)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE4E9EE)),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? _buildEmptyState(provider)
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          MediaQuery.viewPaddingOf(context).bottom + 32,
                        ),
                        itemCount:
                            entries.length + (provider.hasMoreLedger ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == entries.length) {
                            return _loadMoreButton(provider);
                          }
                          return _entryTile(entries[index]);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _matchesPeriod(CustomerDepositLedgerEntry entry) {
    final date = entry.createdAt?.toLocal();
    if (date == null) return false;
    final start = DateTime(_start.year, _start.month, _start.day);
    final end = DateTime(_end.year, _end.month, _end.day, 23, 59, 59, 999);
    return !date.isBefore(start) && !date.isAfter(end);
  }

  Widget _periodButton() => OutlinedButton.icon(
    onPressed: _pickPeriod,
    icon: const Icon(Icons.calendar_today_outlined, size: 16),
    label: Text(
      '${DateFormat('d MMM yyyy', 'id_ID').format(_start)} - ${DateFormat('d MMM yyyy', 'id_ID').format(_end)}',
    ),
    style: OutlinedButton.styleFrom(
      foregroundColor: AppPalette.ink,
      backgroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFFE4E9EE)),
      padding: const EdgeInsets.symmetric(vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Future<void> _pickPeriod() async {
    final range = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DepositPeriodFilterSheet(
        initialRange: DateTimeRange(start: _start, end: _end),
      ),
    );
    if (range == null) return;
    setState(() {
      _start = range.start;
      _end = range.end;
    });
    await _fetchHistory();
  }

  Future<void> _fetchHistory({bool append = false}) =>
      context.read<CustomerDepositProvider>().fetchLedger(
        widget.customer.id,
        start: _start,
        end: _end,
        append: append,
      );

  Widget _buildEmptyState(CustomerDepositProvider provider) {
    final lastActivity = provider.lastActivityAt?.toLocal();
    final hasActiveSearchOrTab = _query.trim().isNotEmpty || selectedTab != 0;
    if (lastActivity == null ||
        hasActiveSearchOrTab ||
        !_isDefaultSevenDayRange) {
      return const EmptyStateWidget.laporan(
        imagePath: MascotAssets.emptyDeposit,
        title: 'Belum ada aktivitas deposit',
        message: 'Coba ubah periode, pencarian, atau filter aktivitas.',
      );
    }

    return EmptyStateWidget.laporan(
      imagePath: MascotAssets.emptyDeposit,
      title: 'Tidak ada aktivitas dalam 7 hari terakhir',
      message:
          'Aktivitas terakhir ${DateFormat('d MMM yyyy', 'id_ID').format(lastActivity)}.',
      actionLabel: 'Tampilkan aktivitas terakhir',
      onAction: () async {
        setState(() {
          _start = DateTime(
            lastActivity.year,
            lastActivity.month,
            lastActivity.day,
          );
          _end = _start;
        });
        await _fetchHistory();
      },
    );
  }

  Widget _loadMoreButton(CustomerDepositProvider provider) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 20),
    child: OutlinedButton(
      onPressed: provider.loading ? null : () => _fetchHistory(append: true),
      child: Text(provider.loading ? 'Memuat...' : 'Muat lebih banyak'),
    ),
  );

  bool get _isDefaultSevenDayRange {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(_start.year, _start.month, _start.day);
    final end = DateTime(_end.year, _end.month, _end.day);
    return start == today.subtract(const Duration(days: 6)) && end == today;
  }

  Future<void> _loadRemainingHistory() async {
    final provider = context.read<CustomerDepositProvider>();
    if (provider.loading) return;
    while (mounted && provider.hasMoreLedger) {
      await _fetchHistory(append: true);
    }
  }

  Future<void> _showExportSheet() => blockExportIfExpired(context)
      ? Future<void>.value()
      : showModalBottomSheet<void>(
          context: context,
          backgroundColor: Colors.transparent,
          builder: (sheetContext) => ReportDownloadSheet(
            isExporting: _isExporting,
            description:
                'Download mutasi ${widget.customer.name} sesuai periode dan filter aktif.',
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

  Future<void> _export({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final allRows = await context
          .read<CustomerDepositProvider>()
          .fetchAllLedger(widget.customer.id, start: _start, end: _end);
      final rows = allRows
          .where(_matchesPeriod)
          .where(_matchesTab)
          .where(_matchesQuery)
          .toList();
      final logo = pdf ? await ReportExportService.loadLogoBytes() : null;
      if (!mounted) return;
      final doc = _buildExportDocument(rows, logo);
      final safeName = ReportExportBuilder.sanitizeText(
        widget.customer.name,
      ).replaceAll(' ', '_').toLowerCase();
      final extension = pdf ? 'pdf' : 'xlsx';
      final fileName =
          'riwayat_deposit_${safeName}_${ReportExportBuilder.formatFileDate(_start)}_sd_${ReportExportBuilder.formatFileDate(_end)}.$extension';
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: doc,
          fileName: fileName,
          shareTitle: 'Riwayat Deposit ${widget.customer.name}',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: doc,
          fileName: fileName,
          shareTitle: 'Riwayat Deposit ${widget.customer.name}',
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  ReportPdfDocument _buildExportDocument(
    List<CustomerDepositLedgerEntry> rows,
    Uint8List? logo,
  ) {
    double total(String activity, String type) {
      final result = rows.where((e) => e.depositType == type).fold<double>(0, (
        sum,
        e,
      ) {
        if (activity == 'TOP_UP') {
          if (e.entryType == 'TOP_UP' || e.entryType == 'CORRECTION') {
            return sum + e.amount;
          }
          if (e.entryType == 'REFUND') return sum - e.amount;
        }
        if (activity == 'USAGE') {
          if (e.entryType == 'USAGE') return sum + e.amount;
          if (e.entryType == 'USAGE_REVERSAL') return sum - e.amount;
        }
        return sum;
      });
      return result < 0 ? 0 : result;
    }

    String activityLabel(String value) => value == 'CORRECTION'
        ? 'Koreksi Deposit'
        : value == 'TOP_UP'
        ? 'Top Up Deposit'
        : value == 'REFUND'
        ? 'Pengembalian Deposit'
        : value == 'USAGE_REVERSAL'
        ? 'Pembatalan Pemakaian'
        : 'Pemakaian Deposit';
    String typeLabel(String value) => value == 'KG' ? 'Kiloan' : 'Rupiah';
    String amount(CustomerDepositLedgerEntry e) {
      if (e.depositType != 'KG') return _money.format(e.amount);
      final kg = '${formatCompactQuantity(e.amount)} Kg';
      // Top up kiloan: tampilkan juga nilai rupiah yang dibayar pelanggan.
      return e.paidAmount > 0
          ? '$kg\n${_money.format(e.paidAmount)} dibayar'
          : kg;
    }

    String balance(CustomerDepositLedgerEntry e) => e.depositType == 'KG'
        ? '${formatCompactQuantity(e.balanceAfter)} Kg'
        : _money.format(e.balanceAfter);

    return ReportPdfDocument(
      title: 'Riwayat Deposit ${widget.customer.name}',
      subtitle: 'Mutasi deposit pelanggan sesuai periode dan filter aktif.',
      periodLabel: 'Periode Riwayat Deposit',
      rangeLabel: ReportExportBuilder.formatDateRange(_start, _end),
      filterLabel: selectedTab == 0 ? 'Semua aktivitas' : tabs[selectedTab],
      primaryValue: '${rows.length} Aktivitas',
      primaryCaption: 'Total mutasi dalam periode',
      metrics: [
        ReportPdfMetric(
          title: 'Top Up Rupiah',
          value: _money.format(total('TOP_UP', 'RUPIAH')),
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
        ReportPdfMetric(
          title: 'Top Up Kiloan',
          value: '${formatCompactQuantity(total('TOP_UP', 'KG'))} Kg',
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
        ReportPdfMetric(
          title: 'Pemakaian Rupiah',
          value: _money.format(total('USAGE', 'RUPIAH')),
          background: PdfColor.fromHex('#FFF0ED'),
          accent: PdfColor.fromHex('#FF6B4A'),
        ),
        ReportPdfMetric(
          title: 'Pemakaian Kiloan',
          value: '${formatCompactQuantity(total('USAGE', 'KG'))} Kg',
          background: PdfColor.fromHex('#FFF0ED'),
          accent: PdfColor.fromHex('#FF6B4A'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Mutasi Deposit',
          subtitle: 'Pelanggan: ${widget.customer.name}',
          headers: const [
            'Waktu',
            'Aktivitas',
            'Jenis',
            'Nilai',
            'Saldo Setelah',
            'Petugas',
          ],
          rows: rows
              .map(
                (e) => [
                  e.createdAt == null
                      ? '-'
                      : DateFormat(
                          'dd MMM yyyy HH:mm',
                          'id_ID',
                        ).format(e.createdAt!.toLocal()),
                  activityLabel(e.entryType),
                  typeLabel(e.depositType),
                  amount(e),
                  balance(e),
                  e.createdByName.trim().isEmpty ? 'Sistem' : e.createdByName,
                ],
              )
              .toList(),
        ),
      ],
      logoBytes: logo,
    );
  }

  bool _matchesTab(CustomerDepositLedgerEntry entry) {
    if (selectedTab == 0) return true;
    if (selectedTab == 1) {
      return entry.entryType == 'TOP_UP';
    }
    if (selectedTab == 2) return entry.entryType == 'USAGE';
    if (selectedTab == 3) return entry.entryType == 'CORRECTION';
    return entry.entryType == 'REFUND';
  }

  bool _matchesQuery(CustomerDepositLedgerEntry entry) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    final activity = entry.entryType == 'CORRECTION'
        ? 'koreksi deposit'
        : entry.entryType == 'TOP_UP'
        ? 'top up deposit'
        : entry.entryType == 'REFUND'
        ? 'pengembalian deposit'
        : entry.entryType == 'USAGE_REVERSAL'
        ? 'pembatalan pemakaian'
        : 'pemakaian deposit';
    return activity.contains(query) ||
        entry.depositType.toLowerCase().contains(query) ||
        entry.createdByName.toLowerCase().contains(query);
  }

  Widget _buildTabs(
    List<CustomerDepositLedgerEntry> ledger,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: List.generate(tabs.length, (index) {
        final count = index == 0
            ? ledger.length
            : ledger.where((entry) {
                return index == 1
                    ? entry.entryType == 'TOP_UP'
                    : index == 2
                    ? entry.entryType == 'USAGE'
                    : index == 3
                    ? entry.entryType == 'CORRECTION'
                    : entry.entryType == 'REFUND';
              }).length;
        final selected = selectedTab == index;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text('${tabs[index]}  $count'),
            selected: selected,
            onSelected: (_) {
              setState(() => selectedTab = index);
              _loadRemainingHistory();
            },
            showCheckmark: false,
            labelStyle: TextStyle(
              color: selected ? Colors.white : AppPalette.ink,
              fontSize: 12,
              fontWeight: AppFont.w600,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            backgroundColor: Colors.white,
            selectedColor: AppPalette.primary,
            side: BorderSide(
              color: selected ? AppPalette.primary : const Color(0xFFE1E7ED),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        );
      }),
    ),
  );

  Widget _entryTile(CustomerDepositLedgerEntry entry) {
    final isTopUp = entry.entryType == 'TOP_UP';
    final isRefund = entry.entryType == 'REFUND';
    final isUsageReversal = entry.entryType == 'USAGE_REVERSAL';
    final isCorrection = entry.entryType == 'CORRECTION';
    final title = isCorrection
        ? 'Koreksi Deposit'
        : isTopUp
        ? 'Top Up Deposit'
        : isRefund
        ? 'Pengembalian Deposit'
        : isUsageReversal
        ? 'Pembatalan Pemakaian'
        : 'Pemakaian Deposit';
    final icon = isCorrection
        ? Icons.edit_note_rounded
        : isTopUp
        ? Icons.north_east_rounded
        : isRefund
        ? Icons.replay_rounded
        : isUsageReversal
        ? Icons.undo_rounded
        : Icons.receipt_long_rounded;
    final balanceDelta = isTopUp
        ? entry.amount.abs()
        : isCorrection
        ? entry.amount
        : isUsageReversal
        ? entry.amount.abs()
        : -entry.amount.abs();
    final positive = balanceDelta > 0;
    final signedAmount = balanceDelta > 0
        ? '+${_formatAmount(balanceDelta, entry.depositType)}'
        : balanceDelta < 0
        ? '-${_formatAmount(balanceDelta.abs(), entry.depositType)}'
        : _formatAmount(0, entry.depositType);
    final cash = entry.paidAmount;
    final cashLabel = cash > 0
        ? 'Uang diterima ${_formatAmount(cash, 'RUPIAH')}'
        : cash < 0
        ? 'Uang dikembalikan ${_formatAmount(cash.abs(), 'RUPIAH')}'
        : 'Tidak ada perpindahan uang';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: () => _openDetailPage(entry),
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: positive
                        ? const Color(0xFFEAF9F0)
                        : const Color(0xFFFFEDEF),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: positive
                        ? const Color(0xFF22B35B)
                        : const Color(0xFFFF1E2D),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 14,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (entry.createdAt != null)
                        Text(
                          '${entry.depositType == 'KG' ? 'Deposit Kg' : 'Deposit Rupiah'} • ${DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(entry.createdAt!.toLocal())}',
                          style: const TextStyle(
                            color: Color(0xFF9AA4AE),
                            fontSize: 10,
                          ),
                        ),
                      if (entry.createdByName.isNotEmpty)
                        Text(
                          'Oleh ${entry.createdByName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppPalette.muted,
                            fontSize: 10,
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        cashLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: cash > 0
                              ? AppPalette.success
                              : cash < 0
                              ? AppPalette.danger
                              : AppPalette.muted,
                          fontSize: 10,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  signedAmount,
                  style: TextStyle(
                    color: positive
                        ? const Color(0xFF00A844)
                        : const Color(0xFFFF1525),
                    fontSize: 14,
                    fontWeight: AppFont.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatAmount(double amount, String type) {
    if (type.toUpperCase() == 'KG') {
      return '${formatCompactQuantity(amount)} Kg';
    }
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(amount);
  }

  Future<void> _openDetailPage(CustomerDepositLedgerEntry entry) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomerDepositDetailScreen(
          customer: widget.customer,
          entry: entry,
        ),
      ),
    );
    if (mounted) {
      await _fetchHistory();
    }
  }

  // Legacy dialog retained for backward compatibility; history now opens the
  // dedicated detail screen through _openDetailPage.
  // ignore: unused_element
  void _showDetail(CustomerDepositLedgerEntry entry) {
    final isTopUp = entry.entryType == 'TOP_UP';
    final isRefund = entry.entryType == 'REFUND';
    final isUsageReversal = entry.entryType == 'USAGE_REVERSAL';
    final isCorrection = entry.entryType == 'CORRECTION';
    final title = isCorrection
        ? 'Detail Koreksi'
        : isTopUp
        ? 'Detail Top Up'
        : isRefund
        ? 'Detail Pengembalian'
        : isUsageReversal
        ? 'Detail Pembatalan Pemakaian'
        : 'Detail Pemakaian';
    final statusTitle = isTopUp
        ? 'Top Up Deposit Berhasil'
        : isRefund
        ? 'Pengembalian Deposit'
        : 'Pemakaian Deposit Berhasil';
    final icon = entry.entryType == 'CORRECTION'
        ? Icons.edit_note_rounded
        : isTopUp
        ? Icons.check_rounded
        : isRefund
        ? Icons.replay_rounded
        : Icons.receipt_long_rounded;
    final iconColor = isTopUp || isRefund
        ? const Color(0xFF27A957)
        : const Color(0xFFFF2635);
    final deltaPrefix = isTopUp || isRefund ? '+' : '-';
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.chevron_left, size: 30),
                      visualDensity: VisualDensity.compact,
                    ),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 16,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: isTopUp || isRefund
                        ? const Color(0xFFE7F7EC)
                        : const Color(0xFFFFEAED),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 27),
                ),
                const SizedBox(height: 12),
                Text(
                  statusTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 15,
                    fontWeight: AppFont.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entry.createdAt == null
                      ? '-'
                      : DateFormat(
                          'dd MMMM yyyy, HH:mm',
                          'id_ID',
                        ).format(entry.createdAt!.toLocal()),
                  style: const TextStyle(
                    color: Color(0xFF7F8992),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'DETAIL TRANSAKSI',
                          style: TextStyle(
                            color: Color(0xFF566982),
                            fontSize: 10,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _detailLine('Pelanggan', widget.customer.name),
                      _detailLine(
                        'No. Transaksi',
                        entry.referenceId.isEmpty ? '-' : entry.referenceId,
                      ),
                      _detailLine('Jenis Deposit', entry.depositType),
                      _detailLine(
                        'Metode Pembayaran',
                        entry.paymentMethod.isEmpty
                            ? 'Manual'
                            : entry.paymentMethod,
                      ),
                      const Divider(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          isRefund
                              ? 'SALDO DIKEMBALIKAN'
                              : isTopUp
                              ? 'SALDO DITAMBAHKAN'
                              : 'SALDO DIGUNAKAN',
                          style: const TextStyle(
                            color: Color(0xFF566982),
                            fontSize: 10,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _detailLine(
                        entry.depositType,
                        '$deltaPrefix${_formatAmount(entry.amount, entry.depositType)}',
                        valueColor: iconColor,
                      ),
                      const Divider(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          isRefund
                              ? 'SALDO SETELAH PENGEMBALIAN'
                              : isTopUp
                              ? 'SALDO SETELAH TOP UP'
                              : 'SALDO SETELAH PEMAKAIAN',
                          style: const TextStyle(
                            color: Color(0xFF566982),
                            fontSize: 10,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _detailLine(
                        entry.depositType,
                        _formatAmount(entry.balanceAfter, entry.depositType),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: const Text(
                      'Kembali',
                      style: TextStyle(fontSize: 12, fontWeight: AppFont.w600),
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

  Widget _detailLine(
    String label,
    String value, {
    Color valueColor = AppPalette.ink,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF806F6C), fontSize: 10),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor,
              fontSize: 11,
              fontWeight: AppFont.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class _DepositHistorySkeleton extends StatelessWidget {
  const _DepositHistorySkeleton();

  @override
  Widget build(BuildContext context) => AppShimmer(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: const [
        AppSkeletonBox(height: 46, radius: 12),
        SizedBox(height: 12),
        Row(
          children: [
            AppSkeletonBox(width: 84, height: 34, radius: 17),
            SizedBox(width: 8),
            AppSkeletonBox(width: 84, height: 34, radius: 17),
            SizedBox(width: 8),
            AppSkeletonBox(width: 96, height: 34, radius: 17),
          ],
        ),
        SizedBox(height: 12),
        AppSkeletonBox(height: 48, radius: 12),
        SizedBox(height: 18),
        AppSkeletonBox(height: 92, radius: 16),
        SizedBox(height: 10),
        AppSkeletonBox(height: 92, radius: 16),
        SizedBox(height: 10),
        AppSkeletonBox(height: 92, radius: 16),
      ],
    ),
  );
}
