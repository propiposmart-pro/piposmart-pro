import 'dart:convert';

import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';

final _currFmt = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

class OmsetSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const OmsetSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => AppSearchField(
    controller: controller,
    onChanged: onChanged,
    hintText: 'Cari nota atau pelanggan',
    height: 48,
  );
}

class OmsetFilterButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool hasActiveFilter;

  const OmsetFilterButton({
    super.key,
    required this.onTap,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    const primaryColor = AppPalette.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          color: hasActiveFilter ? primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasActiveFilter
                ? primaryColor
                : Colors.black.withValues(alpha: 0.06),
          ),
          boxShadow: [
            if (hasActiveFilter)
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Icon(
          Icons.tune_rounded,
          size: 22,
          color: hasActiveFilter ? Colors.white : Colors.black87,
        ),
      ),
    );
  }
}

class OmsetSearchFilterRow extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilterTap;
  final bool hasActiveFilter;

  const OmsetSearchFilterRow({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.onFilterTap,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OmsetSearchField(
            controller: searchController,
            onChanged: onSearchChanged,
          ),
        ),
        const SizedBox(width: 10),
        OmsetFilterButton(onTap: onFilterTap, hasActiveFilter: hasActiveFilter),
      ],
    );
  }
}

class OmsetTotalCard extends StatelessWidget {
  final double total;
  final int totalTransaksi;
  final String? dateLabel;

  const OmsetTotalCard({
    super.key,
    required this.total,
    required this.totalTransaksi,
    this.dateLabel,
  });

  String _formatRupiah(double value) => _currFmt.format(value);

  String _getDateLabel() {
    if (dateLabel != null && dateLabel!.isNotEmpty) return dateLabel!;
    return DateFormat('dd MMMM yyyy', 'id_ID').format(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.25),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppPalette.primary, AppPalette.primaryWarm],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Positioned(
            right: -15,
            bottom: -15,
            child: Opacity(
              opacity: 0.1,
              child: const Icon(
                Icons.wallet_rounded,
                size: 140,
                color: Colors.white,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Penjualan',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatRupiah(total),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: AppFont.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$totalTransaksi',
                            style: const TextStyle(
                              color: AppPalette.primary,
                              fontSize: 18,
                              fontWeight: AppFont.w900,
                            ),
                          ),
                          const Text(
                            'Transaksi',
                            style: TextStyle(
                              color: AppPalette.primary,
                              fontSize: 8,
                              fontWeight: AppFont.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _getDateLabel(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OmsetTransactionCard extends StatelessWidget {
  final OmsetDetail detail;

  const OmsetTransactionCard({super.key, required this.detail});

  void _openDetail(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailPesananScreen(transactionId: detail.nomorNota),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLunas = detail.statusPembayaran.toLowerCase() == 'lunas';
    const primaryColor = AppPalette.primary;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _openDetail(context),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        detail.namaPelanggan,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w900,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _currFmt.format(detail.totalHarga),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w900,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (detail.metodePembayaran != null &&
                        detail.metodePembayaran!.isNotEmpty)
                      _StatusBadge(
                        label: detail.metodePembayaran!.toUpperCase(),
                        color: const Color(0xFF3B82F6),
                        bgColor: const Color(0xFFEFF6FF),
                      ),
                    _StatusBadge(
                      label: isLunas ? 'LUNAS' : 'BELUM LUNAS',
                      color: isLunas
                          ? const Color(0xFF10B981)
                          : const Color(0xFFEF4444),
                      bgColor: isLunas
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFEF2F2),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.radio_button_unchecked_rounded,
                            size: 14,
                            color: Colors.black.withValues(alpha: 0.25),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Masuk: ${detail.tanggalMasuk}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black.withValues(alpha: 0.5),
                                fontWeight: AppFont.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 14,
                            color: Colors.black.withValues(alpha: 0.25),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Est: ${detail.tanggalSelesai}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black.withValues(alpha: 0.5),
                                fontWeight: AppFont.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF1F1F1),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      detail.nomorNota,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w800,
                        color: Colors.black.withValues(alpha: 0.3),
                        letterSpacing: 0.2,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Lihat Detail',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            color: Colors.black.withValues(alpha: 0.4),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 10,
                          color: Colors.black.withValues(alpha: 0.4),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OmsetCountDateRow extends StatelessWidget {
  final int count;
  final String dateLabel;

  const OmsetCountDateRow({
    super.key,
    required this.count,
    required this.dateLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          dateLabel,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: Colors.black54,
          ),
        ),
        Text(
          '$count Transaksi',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;

  const _StatusBadge({
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 9,
        fontWeight: AppFont.w900,
        color: color,
        letterSpacing: 0.5,
      ),
    ),
  );
}

class OmsetBottomBar extends StatelessWidget {
  final VoidCallback onFilter;
  final bool hasActiveFilter;

  const OmsetBottomBar({
    super.key,
    required this.onFilter,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: onFilter,
            icon: Icon(
              Icons.tune_rounded,
              size: 16,
              color: hasActiveFilter ? AppPalette.primary : Colors.black87,
            ),
            label: Text(
              hasActiveFilter ? 'Filter Aktif' : 'Filter',
              style: TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w600,
                color: hasActiveFilter ? AppPalette.primary : Colors.black87,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: hasActiveFilter
                    ? AppPalette.primary
                    : const Color(0xFFEEEEEE),
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: hasActiveFilter
                  ? AppPalette.primary.withValues(alpha: 0.1)
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class OmsetFilterResult {
  final String date;
  final String statusBayar;
  final String? statusPesanan;
  final String? metode;
  final String? pelangganId;
  final String? pelangganNama;

  const OmsetFilterResult({
    required this.date,
    required this.statusBayar,
    this.statusPesanan,
    this.metode,
    this.pelangganId,
    this.pelangganNama,
  });
}

class OmsetFilterSheet extends StatefulWidget {
  final String? currentDate;
  final String statusBayar;
  final String? statusPesanan;
  final String? metode;
  final String? pelangganId;
  final String? pelangganNama;

  const OmsetFilterSheet({
    super.key,
    this.currentDate,
    this.statusBayar = '',
    this.statusPesanan,
    this.metode,
    this.pelangganId,
    this.pelangganNama,
  });

  @override
  State<OmsetFilterSheet> createState() => _OmsetFilterSheetState();
}

class _OmsetFilterSheetState extends State<OmsetFilterSheet> {
  static const Color kPrimary = AppPalette.primary;
  static const Color kBg = Color(0xFFF5F6FA);
  static const Color kBorder = Color(0xFFE8EBF2);
  static const Color kMuted = Color(0xFF6B7280);

  static const _statusBayarOptions = <(String, String)>[
    ('', 'Semua'),
    ('Lunas', 'Lunas'),
    ('Belum Lunas', 'Belum Lunas'),
    ('DP', 'DP'),
    ('Belum Lunas dan DP', 'Belum Lunas & DP'),
  ];

  static const _statusPesananOptions = <String>[
    'Diterima',
    'Diproses',
    'Siap Diambil',
    'Selesai',
    'Batal',
  ];

  List<String> _metodeUsed = const [];

  late DateTime _selectedDate;
  late String _statusBayar;
  String? _statusPesanan;
  String? _metode;
  String? _pelangganId;
  String? _pelangganNama;

  // Status "Selesai" tidak berlaku untuk pesanan yang belum lunas.
  bool get _selesaiDisabled =>
      _statusBayar.startsWith('Belum Lunas') || _statusBayar == 'DP';

  @override
  void initState() {
    super.initState();
    _selectedDate =
        DateTime.tryParse(widget.currentDate ?? '') ?? DateTime.now();
    _statusBayar = widget.statusBayar;
    _statusPesanan = widget.statusPesanan;
    _metode = widget.metode;
    _pelangganId = widget.pelangganId;
    _pelangganNama = widget.pelangganNama;
    _loadMetodeUsed();
  }

  Future<void> _loadMetodeUsed() async {
    try {
      final response = await ApiClient.get(
        ApiEndpoints.reportOmsetMetode,
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body);
      final data = body is Map<String, dynamic> ? body['data'] : null;
      if (data is List && mounted) {
        setState(() {
          _metodeUsed = data.map((e) => e.toString()).toList();
        });
      }
    } catch (_) {
      // Tanpa daftar, chip metode tidak ditampilkan (Semua tetap ada).
    }
  }

  void _reset() {
    setState(() {
      _statusBayar = '';
      _statusPesanan = null;
      _metode = null;
      _pelangganId = null;
      _pelangganNama = null;
    });
  }

  void _setStatusBayar(String value) {
    setState(() {
      _statusBayar = value;
      if (_selesaiDisabled && _statusPesanan == 'Selesai') {
        _statusPesanan = null;
      }
    });
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = DateTime(now.year - 2, 1, 1);
    final initialDate = _selectedDate.isBefore(firstDate)
        ? firstDate
        : (_selectedDate.isAfter(today) ? today : _selectedDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: today,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: kPrimary,
            onPrimary: Colors.white,
            onSurface: Colors.black87,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickCustomer() async {
    final picked = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CustomerPickerSheet(),
    );
    if (picked != null) {
      setState(() {
        _pelangganId = picked.id;
        _pelangganNama = picked.name;
      });
    }
  }

  void _apply() {
    Navigator.pop(
      context,
      OmsetFilterResult(
        date: DateFormat('yyyy-MM-dd').format(_selectedDate),
        statusBayar: _statusBayar,
        statusPesanan: _statusPesanan,
        metode: _metode,
        pelangganId: _pelangganId,
        pelangganNama: _pelangganNama,
      ),
    );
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
                child: Icon(icon, size: 16, color: kPrimary),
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

  Widget _pill({
    required String label,
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final Color fg = !enabled
        ? const Color(0xFFB8BEC9)
        : selected
        ? kPrimary
        : const Color(0xFF4B5563);
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppPalette.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? kPrimary : kBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected) ...[
              const Icon(Icons.check_rounded, size: 14, color: kPrimary),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: AppFont.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Pill dibagi dalam grid tiga kolom agar sejajar dan seragam ukurannya.
  Widget _wrapPills(List<Widget> pills) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisSpacing: 8,
    mainAxisSpacing: 8,
    childAspectRatio: 2.6,
    children: pills,
  );

  // Hanya metode yang pernah dipakai outlet, plus metode yang sedang dipilih.
  List<String> get _metodeChoices {
    final list = [..._metodeUsed];
    if (_metode != null && !list.contains(_metode)) list.add(_metode!);
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Filter Penjualan',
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              title: 'Tanggal',
              icon: Icons.calendar_month_rounded,
              child: InkWell(
                onTap: _selectDate,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 17,
                        color: kPrimary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          DateFormat(
                            'dd MMMM yyyy',
                            'id_ID',
                          ).format(_selectedDate),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: kMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _card(
              title: 'Status Bayar',
              icon: Icons.payments_rounded,
              child: _wrapPills([
                for (final (value, label) in _statusBayarOptions)
                  _pill(
                    label: label,
                    selected: _statusBayar == value,
                    enabled: true,
                    onTap: () => _setStatusBayar(value),
                  ),
              ]),
            ),
            _card(
              title: 'Status Pesanan',
              icon: Icons.inventory_2_rounded,
              child: _wrapPills([
                _pill(
                  label: 'Semua',
                  selected: _statusPesanan == null,
                  enabled: true,
                  onTap: () => setState(() => _statusPesanan = null),
                ),
                for (final status in _statusPesananOptions)
                  _pill(
                    label: status,
                    selected: _statusPesanan == status,
                    enabled: !(status == 'Selesai' && _selesaiDisabled),
                    onTap: () => setState(() => _statusPesanan = status),
                  ),
              ]),
            ),
            _card(
              title: 'Metode Pembayaran',
              icon: Icons.account_balance_wallet_rounded,
              child: _wrapPills([
                _pill(
                  label: 'Semua',
                  selected: _metode == null,
                  enabled: true,
                  onTap: () => setState(() => _metode = null),
                ),
                for (final metode in _metodeChoices)
                  _pill(
                    label: metode,
                    selected: _metode == metode,
                    enabled: true,
                    onTap: () => setState(() => _metode = metode),
                  ),
              ]),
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
                        border: Border.all(color: kBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 18,
                            color: kPrimary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _pelangganNama ?? 'Semua Pelanggan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w600,
                                color: _pelangganNama == null
                                    ? const Color(0xFF9CA3AF)
                                    : Colors.black87,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_right_rounded,
                            color: kMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_pelangganId != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _pelangganId = null;
                          _pelangganNama = null;
                        }),
                        child: const Text(
                          'Hapus pilihan pelanggan',
                          style: TextStyle(
                            color: kPrimary,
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

class _CustomerPickerSheet extends StatefulWidget {
  const _CustomerPickerSheet();

  @override
  State<_CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<_CustomerPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    final provider = context.read<CustomerProvider>();
    if (provider.customers.isEmpty) provider.fetchCustomers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerProvider>();
    final list = provider.customers
        .where((c) => c.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.5,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Cari nama pelanggan',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: const Color(0xFFF5F7FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: provider.isLoading && list.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : list.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Pelanggan tidak ditemukan',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final c = list[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFF0F2F5)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFE5DD),
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Image.asset(
                                  customerAvatarAsset(c.gender),
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: AppFont.w700,
                                      color: AppPalette.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.phone.trim().isEmpty
                                        ? 'No. WA belum diisi'
                                        : c.formattedPhone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 32,
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context, c),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppPalette.ink,
                                  side: const BorderSide(
                                    color: Color(0xFFE5E7EB),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Pilih',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: AppFont.w700,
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

class OmsetExportDialog extends StatelessWidget {
  const OmsetExportDialog({super.key});

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    backgroundColor: Colors.white,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.black54,
                ),
              ),
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppPalette.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.upload_file_rounded,
              color: AppPalette.primary,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Export Laporan',
            style: TextStyle(
              fontSize: 17,
              fontWeight: AppFont.w800,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih format export laporan',
            style: TextStyle(fontSize: 12, color: Colors.black45),
          ),
          const SizedBox(height: 22),
          _ExportButton(
            label: 'Export Excel (.xlsx)',
            icon: Icons.table_chart_outlined,
            iconColor: const Color(0xFF10B981),
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(height: 10),
          _ExportButton(
            label: 'Export PDF',
            icon: Icons.picture_as_pdf_outlined,
            iconColor: AppPalette.primary,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}

class _ExportButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _ExportButton({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: iconColor),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: AppFont.w600,
          color: Colors.black87,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Color(0xFFEEEEEE)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        alignment: Alignment.center,
      ),
    ),
  );
}
