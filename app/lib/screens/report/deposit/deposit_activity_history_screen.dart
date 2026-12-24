import 'package:piposmart_pro/screens/report/widgets/report_filter_action.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_font.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/report_export_builder.dart';
import '../../../core/utils/report_export_service.dart';
import '../../../data/models/customer_deposit_model.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/models/deposit_report_model.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/deposit_report_provider.dart';
import '../../../shared/widgets/app_shimmer.dart';
import '../../../shared/widgets/app_page_bar.dart';
import '../../../shared/widgets/custom_toast.dart';
import '../../../shared/widgets/report_download_sheet.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../widgets/report_error_view.dart';
import '../../operational/customer/customer_deposit_history_screen.dart';
import 'deposit_period_filter_sheet.dart';
import 'widgets/deposit_history_filter_sheet.dart';
import 'widgets/deposit_activity_card.dart';
import 'widgets/deposit_activity_overview_card.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

part 'deposit_history_part.dart';

class DepositActivityHistoryScreen extends StatefulWidget {
  final DateTime startDate;
  final DateTime endDate;

  const DepositActivityHistoryScreen({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<DepositActivityHistoryScreen> createState() =>
      _DepositActivityHistoryScreenState();
}

class _DepositActivityHistoryScreenState
    extends State<DepositActivityHistoryScreen> {
  final _searchController = TextEditingController();
  bool _searchOpen = false;
  final _dateFormat = DateFormat('d MMM yyyy', 'id_ID');
  final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  /// Rupiah dan/atau kilogram. Saldo Kg tidak boleh tampil sebagai Rp 0.
  String _amountLabel(double rupiah, double kg) {
    final parts = <String>[
      if (rupiah != 0 || kg == 0) _money.format(rupiah),
      if (kg != 0) '${formatCompactQuantity(kg)} Kilogram',
    ];
    return parts.join(' + ');
  }

  String _activity = '';
  String _depositType = '';
  String _query = '';
  late DateTime _start;
  late DateTime _end;
  Customer? _selectedCustomer;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _start = widget.startDate;
    _end = widget.endDate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      context.read<CustomerProvider>().fetchCustomers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppPageBar(
        backIcon: Icons.chevron_left,
        title: 'Riwayat Deposit',
        onBack: () => Navigator.of(context).maybePop(),
        onExport: _showExportSheet,
        isExporting: _isExporting,
        actions: [
          IconButton(
            tooltip: 'Cari',
            icon: Icon(
              _searchOpen ? Icons.close_rounded : Icons.search_rounded,
            ),
            onPressed: () => setState(() {
              // Menutup pencarian juga mengosongkan kata kunci.
              if (_searchOpen) {
                _searchController.clear();
                _query = '';
              }
              _searchOpen = !_searchOpen;
            }),
          ),
          ReportFilterAction(
            onPressed: _showFilters,
            active: _depositType.isNotEmpty || _selectedCustomer != null,
          ),
        ],
      ),
      body: Consumer<DepositReportProvider>(
        builder: (context, provider, _) {
          final entries = provider.entries.where(_matchesQuery).toList();
          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollEndNotification &&
                  notification.metrics.extentAfter < 220 &&
                  !provider.isLoading &&
                  provider.hasMore) {
                _load(loadMore: true);
              }
              return false;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                18,
                12,
                18,
                MediaQuery.viewPaddingOf(context).bottom + 116,
              ),
              children: [
                DepositActivityOverviewCard(
                  balance: _amountLabel(
                    provider.header.currentRupiah,
                    provider.header.currentKg,
                  ),
                  topUp: _amountLabel(
                    provider.header.totalTopUpRupiah,
                    provider.header.totalTopUpKg,
                  ),
                  usage: _amountLabel(
                    provider.header.totalUsageRupiah,
                    provider.header.totalUsageKg,
                  ),
                  period:
                      '${_dateFormat.format(_start)} – ${_dateFormat.format(_end)}',
                  onSummary: () => _showActivitySummary(provider.header),
                ),
                const SizedBox(height: 14),
                if (_searchOpen) _searchField(),
                if (_depositType.isNotEmpty || _selectedCustomer != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _activeFilterChips(),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Aktivitas terbaru',
                        style: TextStyle(
                          color: AppPalette.ink,
                          fontSize: 18,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${entries.length} mutasi',
                      style: const TextStyle(
                        color: AppPalette.muted,
                        fontSize: 12,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (provider.isLoading)
                  const _DepositLedgerListSkeleton()
                else if (provider.errorMessage != null && !provider.hasLoaded)
                  ReportErrorView(
                    message: provider.errorMessage!,
                    onRetry: _load,
                    color: AppPalette.primary,
                  )
                else if (entries.isEmpty)
                  const EmptyStateWidget.laporan(
                    imagePath: MascotAssets.emptyDeposit,
                    title: 'Belum ada aktivitas deposit',
                    message:
                        'Coba ubah periode, pencarian, atau filter aktivitas.',
                  )
                else
                  ...entries.map(
                    (entry) => DepositActivityCard(
                      entry: entry,
                      onTap: () => _openDetail(entry),
                    ),
                  ),
                if (provider.isLoadingMore)
                  const _DepositLedgerLoadMoreSkeleton(),
              ],
            ),
          );
        },
      ),
    );
  }

  // ignore: unused_element

  String _summaryPeriodLabel() {
    if (_start.year == _end.year) {
      return '${DateFormat('d MMM', 'id_ID').format(_start)} – ${DateFormat('d MMM yyyy', 'id_ID').format(_end)}';
    }
    return '${_dateFormat.format(_start)} – ${_dateFormat.format(_end)}';
  }

  // Kept temporarily while the shared card is rolled out to every deposit list.
  // ignore: unused_element
}

class _DepositLedgerListSkeleton extends StatelessWidget {
  const _DepositLedgerListSkeleton();

  @override
  Widget build(BuildContext context) => AppShimmer(
    child: Column(
      children: List.generate(
        4,
        (_) => const AppSkeletonBox(
          height: 112,
          radius: 18,
          margin: EdgeInsets.only(bottom: 10),
        ),
      ),
    ),
  );
}

class _DepositLedgerLoadMoreSkeleton extends StatelessWidget {
  const _DepositLedgerLoadMoreSkeleton();

  @override
  Widget build(BuildContext context) => const AppShimmer(
    child: AppSkeletonBox(
      height: 84,
      radius: 18,
      margin: EdgeInsets.only(top: 8),
    ),
  );
}
