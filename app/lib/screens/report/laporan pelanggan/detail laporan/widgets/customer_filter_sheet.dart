import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_report_common.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_transaction_card.dart';

enum CustomerQuickRange { today, week, month, custom }

class CustomerFilterResult {
  final TopCustomerItem? customer;
  final DateTime start;
  final DateTime end;
  final CustomerQuickRange quick;
  const CustomerFilterResult(this.customer, this.start, this.end, this.quick);
}

/// Halaman "Filter Pelanggan" (layar penuh, gaya sama dengan Filter Penjualan).
class CustomerFilterSheet extends StatefulWidget {
  final List<TopCustomerItem> customers;
  final TopCustomerItem? initialCustomer;
  final DateTime initialStart;
  final DateTime initialEnd;
  final CustomerQuickRange initialQuick;

  const CustomerFilterSheet({
    super.key,
    required this.customers,
    required this.initialCustomer,
    required this.initialStart,
    required this.initialEnd,
    required this.initialQuick,
  });

  @override
  State<CustomerFilterSheet> createState() => _CustomerFilterSheetState();
}

class _CustomerFilterSheetState extends State<CustomerFilterSheet> {
  static const Color kPrimary = AppPalette.primary;
  static const Color kBg = Color(0xFFF5F6FA);
  static const Color kBorder = Color(0xFFE8EBF2);
  static const Color kMuted = Color(0xFF6B7280);

  late TopCustomerItem? _customer = widget.initialCustomer;
  late DateTime _start = widget.initialStart;
  late DateTime _end = widget.initialEnd;
  late CustomerQuickRange _quick = widget.initialQuick;

  void _setQuick(CustomerQuickRange range) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _quick = range;
      switch (range) {
        case CustomerQuickRange.today:
          _start = today;
          _end = today;
        case CustomerQuickRange.week:
          _start = today.subtract(Duration(days: today.weekday - 1));
          _end = today;
        case CustomerQuickRange.month:
          _start = DateTime(now.year, now.month);
          _end = today;
        case CustomerQuickRange.custom:
          break;
      }
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(
        DateTime.now().year - 2,
        DateTime.now().month,
        DateTime.now().day,
      ),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AppPalette.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
            surfaceTint: Colors.transparent,
            onSurface: Colors.black87,
          ),
          dialogTheme: const DialogThemeData(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
          ),
          datePickerTheme: const DatePickerThemeData(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            headerBackgroundColor: Colors.white,
            headerForegroundColor: Colors.black87,
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: AppPalette.primary),
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _quick = CustomerQuickRange.custom;
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = picked;
      } else {
        _end = picked;
        if (_start.isAfter(_end)) _start = picked;
      }
    });
  }

  Future<void> _pickCustomer() async {
    final picked = await showModalBottomSheet<TopCustomerItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CustomerPicker(
        customers: widget.customers,
        selectedId: _customer?.id,
      ),
    );
    if (picked != null) setState(() => _customer = picked);
  }

  void _reset() {
    setState(() => _customer = null);
    _setQuick(CustomerQuickRange.month);
  }

  void _apply() => Navigator.pop(
    context,
    CustomerFilterResult(_customer, _start, _end, _quick),
  );

  String _fmt(DateTime d) => DateFormat('dd MMMM yyyy', 'id_ID').format(d);

  Widget _card({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w800,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _pill(String label, CustomerQuickRange range) {
    final selected = _quick == range;
    return GestureDetector(
      onTap: () => _setQuick(range),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? kPrimary : kBg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w700,
            color: selected ? Colors.white : const Color(0xFF374151),
          ),
        ),
      ),
    );
  }

  Widget _selector({
    required IconData icon,
    required String text,
    required bool placeholder,
    required VoidCallback onTap,
    Widget? leading,
    IconData trailing = Icons.keyboard_arrow_down_rounded,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: kBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            leading ?? Icon(icon, size: 17, color: kPrimary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w600,
                  color: placeholder ? const Color(0xFF9CA3AF) : Colors.black87,
                ),
              ),
            ),
            Icon(trailing, color: kMuted),
          ],
        ),
      ),
    );
  }

  Widget _selectedCustomerTile(TopCustomerItem c) {
    return InkWell(
      onTap: _pickCustomer,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: AppPalette.primaryPale,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kPrimary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            CrAvatar(
              name: c.nama,
              gender: crGenderLabel(c.jenisKelamin),
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: AppFont.w800,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.noHp.isEmpty ? 'Ketuk untuk mengganti' : c.noHp,
                    style: const TextStyle(fontSize: 12, color: kMuted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus pilihan',
              onPressed: () => setState(() => _customer = null),
              icon: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: kPrimary,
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
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Filter Pelanggan',
          style: TextStyle(
            fontSize: 16,
            fontWeight: AppFont.w800,
            color: Colors.black87,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _reset,
            child: const Text(
              'Reset',
              style: TextStyle(color: kPrimary, fontWeight: AppFont.w800),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              title: 'Pelanggan',
              child: _customer == null
                  ? _selector(
                      icon: Icons.person_outline_rounded,
                      text: 'Semua Pelanggan',
                      placeholder: true,
                      onTap: _pickCustomer,
                      trailing: Icons.keyboard_arrow_right_rounded,
                    )
                  : _selectedCustomerTile(_customer!),
            ),
            _card(
              title: 'Pilihan Cepat',
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 2.6,
                children: [
                  _pill('Hari Ini', CustomerQuickRange.today),
                  _pill('Minggu Ini', CustomerQuickRange.week),
                  _pill('Bulan Ini', CustomerQuickRange.month),
                ],
              ),
            ),
            _card(
              title: 'Rentang Tanggal',
              child: Column(
                children: [
                  _selector(
                    icon: Icons.calendar_today_rounded,
                    text: 'Mulai: ${_fmt(_start)}',
                    placeholder: false,
                    onTap: () => _pickDate(isStart: true),
                  ),
                  const SizedBox(height: 10),
                  _selector(
                    icon: Icons.event_rounded,
                    text: 'Akhir: ${_fmt(_end)}',
                    placeholder: false,
                    onTap: () => _pickDate(isStart: false),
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
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 16,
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
                  side: const BorderSide(color: kBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Kembali',
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _apply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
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

class CustomerPicker extends StatefulWidget {
  final List<TopCustomerItem> customers;
  final String? selectedId;
  const CustomerPicker({super.key, required this.customers, this.selectedId});

  @override
  State<CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<CustomerPicker> {
  final TextEditingController _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.customers
        : widget.customers
              .where(
                (c) => c.nama.toLowerCase().contains(q) || c.noHp.contains(q),
              )
              .toList();
    final media = MediaQuery.of(context);
    return Container(
      height: media.size.height * 0.75,
      padding: EdgeInsets.fromLTRB(16, 16, 16, media.viewInsets.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          TextField(
            controller: _ctrl,
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              hintText: 'Cari nama pelanggan',
              hintStyle: const TextStyle(
                color: Color(0xFF9CA3AF),
                fontSize: 14,
              ),
              prefixIcon: const Icon(Icons.search_rounded, color: crInk),
              filled: true,
              fillColor: const Color(0xFFF5F6FA),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE8EBF2)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE8EBF2)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppPalette.primary),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Text(
                      'Pelanggan tidak ditemukan',
                      style: TextStyle(color: crMuted),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.only(bottom: media.padding.bottom + 12),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      final selected = c.id == widget.selectedId;
                      return Container(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected
                                ? AppPalette.primary.withValues(alpha: 0.5)
                                : const Color(0xFFE8EBF2),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0D000000),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            CrAvatar(
                              name: c.nama,
                              gender: crGenderLabel(c.jenisKelamin),
                              size: 44,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.nama,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: AppFont.w800,
                                      color: Color(0xFF2C3E50),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.noHp.isEmpty ? '-' : c.noHp,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF8E96A3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 36,
                              child: selected
                                  ? FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, c),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppPalette.primary,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Dipilih',
                                        style: TextStyle(
                                          fontWeight: AppFont.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    )
                                  : OutlinedButton(
                                      onPressed: () =>
                                          Navigator.pop(context, c),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.black87,
                                        side: const BorderSide(
                                          color: Color(0xFFE5E7EB),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Pilih',
                                        style: TextStyle(
                                          fontWeight: AppFont.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
