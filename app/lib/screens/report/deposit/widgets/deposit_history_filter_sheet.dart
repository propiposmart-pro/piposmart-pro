import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/data/models/customer_deposit_model.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/deposit_report_model.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';
import 'package:piposmart_pro/providers/deposit_report_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_page_bar.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/operational/customer/customer_deposit_history_screen.dart';
import 'package:piposmart_pro/screens/report/deposit/deposit_period_filter_sheet.dart';
import 'package:piposmart_pro/screens/report/deposit/widgets/deposit_activity_card.dart';

class DepositHistoryFilterResult {
  final String depositType;
  final Customer? customer;
  final DateTimeRange period;

  const DepositHistoryFilterResult({
    required this.depositType,
    required this.customer,
    required this.period,
  });
}

InputDecoration depositHistoryFilterInputDecoration() => InputDecoration(
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  filled: true,
  fillColor: Colors.white,
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: Colors.black.withValues(alpha: .08)),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppPalette.primary, width: 1.5),
  ),
);

Widget depositHistoryYearPicker(int year, ValueChanged<int> onChanged) =>
    DropdownButtonFormField<int>(
      initialValue: year,
      isExpanded: true,
      menuMaxHeight: 280,
      decoration: depositHistoryFilterInputDecoration(),
      items: List.generate(4, (index) => DateTime.now().year - index)
          .map((value) => DropdownMenuItem(value: value, child: Text('$value')))
          .toList(),
      onChanged: (value) => onChanged(value ?? year),
    );

Widget depositHistoryDateField({
  required String label,
  required DateTime value,
  required VoidCallback onTap,
}) => InkWell(
  onTap: onTap,
  borderRadius: BorderRadius.circular(14),
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppPalette.primary.withValues(alpha: .3)),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.calendar_month_rounded,
          size: 16,
          color: AppPalette.primary,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: AppFont.w700,
                  color: Color(0xFF9B8E88),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                DateFormat('dd-MM-yy', 'id_ID').format(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  ),
);

class DepositHistoryFilterSheet extends StatefulWidget {
  final String depositType;
  final Customer? selectedCustomer;
  final List<Customer> customers;
  final DateTimeRange initialPeriod;

  const DepositHistoryFilterSheet({
    required this.depositType,
    required this.selectedCustomer,
    required this.customers,
    required this.initialPeriod,
  });

  @override
  State<DepositHistoryFilterSheet> createState() => _HistoryFilterSheetState();
}

class _HistoryFilterSheetState extends State<DepositHistoryFilterSheet> {
  late String selectedType;
  Customer? customer;
  late DateTimeRange period;
  late DateTime today;
  late DateTime weekStart;
  late String periodMode;
  late int periodMonth;
  late int periodYear;

  @override
  void initState() {
    super.initState();
    selectedType = widget.depositType;
    customer = widget.selectedCustomer;
    period = widget.initialPeriod;
    final now = DateTime.now();
    today = DateTime(now.year, now.month, now.day);
    weekStart = today.subtract(const Duration(days: 6));
    periodMode = period.start == weekStart && period.end == today
        ? 'Minggu Ini'
        : 'Custom';
    periodMonth = period.start.month;
    periodYear = period.start.year;
  }

  DateTimeRange activePeriod() {
    if (periodMode == 'Bulanan') {
      final start = DateTime(periodYear, periodMonth, 1);
      final end = DateTime(periodYear, periodMonth + 1, 0);
      return DateTimeRange(start: start, end: end.isAfter(today) ? today : end);
    }
    if (periodMode == 'Tahunan') {
      final start = DateTime(periodYear, 1, 1);
      final end = DateTime(periodYear, 12, 31);
      return DateTimeRange(start: start, end: end.isAfter(today) ? today : end);
    }
    if (periodMode == 'Minggu Ini') {
      return DateTimeRange(start: weekStart, end: today);
    }
    return period;
  }

  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1B2A4A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 16, color: AppPalette.primary),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _typePill(String label, String value) {
    final selected = selectedType == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedType = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppPalette.primarySoft : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.primary : const Color(0xFFE8EBF2),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: AppPalette.primary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: AppFont.w700,
                  color: selected
                      ? AppPalette.primary
                      : const Color(0xFF4B5563),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCustomer() async {
    final selection = await showModalBottomSheet<DepositCustomerPick>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DepositHistoryCustomerPicker(
        customers: widget.customers,
        selectedCustomer: customer,
      ),
    );
    if (selection != null) {
      setState(() => customer = selection.customer);
    }
  }

  void _resetAll() => setState(() {
    selectedType = '';
    customer = null;
    periodMode = 'Minggu Ini';
    period = DateTimeRange(start: weekStart, end: today);
    periodMonth = today.month;
    periodYear = today.year;
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppPalette.ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Filter Deposit',
          style: TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _resetAll,
            child: const Text(
              'Reset',
              style: TextStyle(
                color: AppPalette.primary,
                fontWeight: AppFont.w800,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              title: 'Periode Laporan',
              icon: Icons.calendar_month_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 54,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F7FB),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const modes = [
                          'Minggu Ini',
                          'Bulanan',
                          'Tahunan',
                          'Custom',
                        ];
                        final selected = modes.indexOf(periodMode).clamp(0, 3);
                        final width = constraints.maxWidth / modes.length;
                        return Stack(
                          children: [
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              left: selected * width,
                              top: 0,
                              bottom: 0,
                              width: width,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppPalette.primary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            Row(
                              children: modes
                                  .map(
                                    (mode) => Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => setState(() {
                                          final previousPeriod = activePeriod();
                                          periodMode = mode;
                                          if (mode == 'Custom') {
                                            period = previousPeriod;
                                          }
                                        }),
                                        child: Center(
                                          child: Text(
                                            mode,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: AppFont.w800,
                                              color: periodMode == mode
                                                  ? Colors.white
                                                  : const Color(0xFF8B98A8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (periodMode == 'Bulanan')
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<int>(
                            initialValue: periodMonth,
                            isExpanded: true,
                            menuMaxHeight: 280,
                            decoration: depositHistoryFilterInputDecoration(),
                            items:
                                const [
                                      'Januari',
                                      'Februari',
                                      'Maret',
                                      'April',
                                      'Mei',
                                      'Juni',
                                      'Juli',
                                      'Agustus',
                                      'September',
                                      'Oktober',
                                      'November',
                                      'Desember',
                                    ]
                                    .asMap()
                                    .entries
                                    .map(
                                      (entry) => DropdownMenuItem(
                                        value: entry.key + 1,
                                        child: Text(entry.value),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (value) => setState(
                              () => periodMonth = value ?? periodMonth,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: depositHistoryYearPicker(periodYear, (value) {
                            setState(() => periodYear = value);
                          }),
                        ),
                      ],
                    )
                  else if (periodMode == 'Tahunan')
                    depositHistoryYearPicker(periodYear, (value) {
                      setState(() => periodYear = value);
                    }),
                  if (periodMode == 'Bulanan' || periodMode == 'Tahunan')
                    const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: depositHistoryDateField(
                          label: 'Tanggal Mulai',
                          value: activePeriod().start,
                          onTap: () async {
                            final selected = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(
                                DateTime.now().year - 2,
                                DateTime.now().month,
                                DateTime.now().day,
                              ),
                              lastDate: today,
                              initialDateRange: activePeriod(),
                            );
                            if (selected != null) {
                              setState(() {
                                period = selected;
                                periodMode = 'Custom';
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: depositHistoryDateField(
                          label: 'Tanggal Selesai',
                          value: activePeriod().end,
                          onTap: () async {
                            final selected = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(
                                DateTime.now().year - 2,
                                DateTime.now().month,
                                DateTime.now().day,
                              ),
                              lastDate: today,
                              initialDateRange: activePeriod(),
                            );
                            if (selected != null) {
                              setState(() {
                                period = selected;
                                periodMode = 'Custom';
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _card(
              title: 'Jenis Saldo',
              icon: Icons.account_balance_wallet_rounded,
              child: Row(
                children: [
                  _typePill('Semua', ''),
                  const SizedBox(width: 8),
                  _typePill('Rupiah', 'RUPIAH'),
                  const SizedBox(width: 8),
                  _typePill('Kg', 'KG'),
                ],
              ),
            ),
            _card(
              title: 'Pelanggan',
              icon: Icons.person_rounded,
              child: Column(
                children: [
                  InkWell(
                    onTap: _pickCustomer,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE8EBF2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 18,
                            color: AppPalette.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              customer?.name ?? 'Semua pelanggan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w600,
                                color: customer == null
                                    ? const Color(0xFF9CA3AF)
                                    : AppPalette.ink,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_right_rounded,
                            color: AppPalette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (customer != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() => customer = null),
                        child: const Text(
                          'Hapus pilihan pelanggan',
                          style: TextStyle(
                            color: AppPalette.primary,
                            fontSize: 12,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  side: const BorderSide(color: Color(0xFFE8EBF2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Kembali',
                  style: TextStyle(
                    color: AppPalette.ink,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(
                  context,
                  DepositHistoryFilterResult(
                    depositType: selectedType,
                    customer: customer,
                    period: activePeriod(),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 52),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Terapkan Filter',
                  style: TextStyle(fontWeight: AppFont.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DepositCustomerPick {
  final Customer? customer;
  const DepositCustomerPick(this.customer);
}

class DepositHistoryCustomerPicker extends StatefulWidget {
  final List<Customer> customers;
  final Customer? selectedCustomer;

  const DepositHistoryCustomerPicker({
    required this.customers,
    required this.selectedCustomer,
  });

  @override
  State<DepositHistoryCustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<DepositHistoryCustomerPicker> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final customers = widget.customers.where((item) {
      return query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.phone.toLowerCase().contains(query) ||
          item.kode.toLowerCase().contains(query);
    }).toList();
    return Container(
      height: MediaQuery.sizeOf(context).height * .75,
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.viewPaddingOf(context).bottom + 16,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 0, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pilih Pelanggan',
                    style: TextStyle(fontSize: 18, fontWeight: AppFont.w900),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.black38),
                ),
              ],
            ),
          ),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Cari pelanggan atau nomor WA',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: const Color(0xFFF7F9FB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: customers.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  final selected = widget.selectedCustomer == null;
                  return _customerTile(
                    title: 'Semua pelanggan',
                    subtitle: 'Tampilkan aktivitas seluruh pelanggan',
                    selected: selected,
                    onTap: () =>
                        Navigator.pop(context, const DepositCustomerPick(null)),
                  );
                }
                final item = customers[index - 1];
                return _customerTile(
                  title: item.name,
                  subtitle: item.phone.trim().isEmpty
                      ? 'No. WA belum diisi'
                      : item.phone,
                  selected: item.id == widget.selectedCustomer?.id,
                  onTap: () =>
                      Navigator.pop(context, DepositCustomerPick(item)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _customerTile({
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Material(
      color: selected ? AppPalette.primaryPale : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: selected
                    ? AppPalette.primary.withValues(alpha: .12)
                    : const Color(0xFFF1F4F7),
                child: Icon(
                  title == 'Semua pelanggan'
                      ? Icons.groups_rounded
                      : Icons.person_outline_rounded,
                  color: selected ? AppPalette.primary : AppPalette.muted,
                  size: 22,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: selected ? AppFont.w800 : AppFont.w700,
                        color: selected ? AppPalette.primary : AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppPalette.muted,
                        fontSize: 12,
                        fontWeight: AppFont.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppPalette.primary,
                  size: 22,
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFB7C0CA),
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
