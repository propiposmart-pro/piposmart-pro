import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

enum PiutangTab { jatuhTempo, belumJatuhTempo }

class PiutangFilterResult {
  final PiutangFilter filter;
  final PiutangTab tab;
  const PiutangFilterResult(this.filter, this.tab);
}

/// Halaman filter Laporan Piutang: kategori, pelanggan, dan rentang tanggal.
class PiutangFilterPage extends StatefulWidget {
  final PiutangFilter initialFilter;
  final PiutangTab initialTab;
  final List<String> pelangganList;

  const PiutangFilterPage({
    super.key,
    required this.initialFilter,
    required this.initialTab,
    required this.pelangganList,
  });

  @override
  State<PiutangFilterPage> createState() => _PiutangFilterPageState();
}

class _PiutangFilterPageState extends State<PiutangFilterPage> {
  static const _border = Color(0xFFE8EBF2);
  static final _fmt = DateFormat('dd MMM yyyy', 'id_ID');

  late PiutangTab _tab = widget.initialTab;
  late String _mode = widget.initialFilter.tanggalMulai == null
      ? 'Hari Ini'
      : widget.initialFilter.filterBerdasarkan;
  late String? _pelanggan = widget.initialFilter.namaPelanggan;
  late DateTime _start =
      widget.initialFilter.tanggalMulai ??
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late DateTime _end =
      widget.initialFilter.tanggalSelesai ??
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _quick(String mode) {
    final t = _today;
    setState(() {
      _mode = mode;
      _end = t;
      _start = switch (mode) {
        'Hari Ini' => t,
        'Bulan Ini' => DateTime(t.year, t.month, 1),
        _ => t.subtract(const Duration(days: 6)),
      };
    });
  }

  void _reset() {
    setState(() {
      _tab = PiutangTab.jatuhTempo;
      _pelanggan = null;
    });
    _quick('Hari Ini');
  }

  Future<void> _pickDate(bool isStart) async {
    final r = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      // Maksimum riwayat 2 tahun ke belakang; tanggal masa depan dikunci.
      firstDate: DateTime(_today.year - 2, _today.month, _today.day),
      lastDate: _today,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppPalette.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (r == null) return;
    setState(() {
      _mode = 'Custom';
      if (isStart) {
        _start = r;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = r;
        if (_start.isAfter(_end)) _start = _end;
      }
    });
  }

  Future<void> _pickCustomer() async {
    final picked = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _CustomerPicker(names: widget.pelangganList, selected: _pelanggan),
    );
    // '' = pilihan "Semua Pelanggan".
    if (picked != null) {
      setState(() => _pelanggan = picked.isEmpty ? null : picked);
    }
  }

  void _apply() {
    Navigator.pop(
      context,
      PiutangFilterResult(
        PiutangFilter(
          filterBerdasarkan: _mode,
          namaPelanggan: _pelanggan,
          tanggalMulai: _start,
          tanggalSelesai: _end,
        ),
        _tab,
      ),
    );
  }

  Widget _card(String title, IconData icon, Widget child) => Container(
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

  Widget _pill(String label, bool selected, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppPalette.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppPalette.primary : _border,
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
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,

                overflow: TextOverflow.visible,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: AppFont.w700,
                  color: selected
                      ? AppPalette.primary
                      : const Color(0xFF4B5563),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dateBox(String label, DateTime d, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppPalette.muted),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _fmt.format(d),
                      style: const TextStyle(
                        fontWeight: AppFont.w700,
                        fontSize: 13,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 15,
                    color: AppPalette.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      );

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
          'Filter Piutang Pelanggan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _reset,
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
          children: [
            _card(
              'Kategori',
              Icons.category_rounded,
              Row(
                children: [
                  _pill(
                    'Jatuh Tempo',
                    _tab == PiutangTab.jatuhTempo,
                    () => setState(() => _tab = PiutangTab.jatuhTempo),
                  ),
                  const SizedBox(width: 8),
                  _pill(
                    'Belum Jatuh Tempo',
                    _tab == PiutangTab.belumJatuhTempo,
                    () => setState(() => _tab = PiutangTab.belumJatuhTempo),
                  ),
                ],
              ),
            ),
            _card(
              'Pelanggan',
              Icons.person_rounded,
              Column(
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
                        border: Border.all(color: _border),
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
                              _pelanggan ?? 'Semua Pelanggan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w600,
                                color: _pelanggan == null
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
                  if (_pelanggan != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() => _pelanggan = null),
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
            _card(
              'Pilihan Cepat',
              Icons.bolt_rounded,
              Row(
                children: [
                  for (final m in const [
                    'Hari Ini',
                    'Minggu Ini',
                    'Bulan Ini',
                  ]) ...[
                    _pill(m, _mode == m, () => _quick(m)),
                    if (m != 'Bulan Ini') const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            _card(
              'Rentang Tanggal',
              Icons.calendar_month_rounded,
              Row(
                children: [
                  Expanded(
                    child: _dateBox(
                      'Tanggal Mulai',
                      _start,
                      () => _pickDate(true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _dateBox(
                      'Tanggal Akhir',
                      _end,
                      () => _pickDate(false),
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
                onPressed: _reset,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  side: const BorderSide(color: _border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Reset',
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
                onPressed: _apply,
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

class _CustomerPicker extends StatefulWidget {
  final List<String> names;
  final String? selected;
  const _CustomerPicker({required this.names, required this.selected});

  @override
  State<_CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<_CustomerPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.names
        .where((n) => n.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Color(0xFFF6F7FB),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFE0E3EA),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Pilih Pelanggan',
                style: TextStyle(fontSize: 17, fontWeight: AppFont.w800),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: 'Cari pelanggan',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: list.length + 1,
              itemBuilder: (context, i) {
                final name = i == 0 ? 'Semua Pelanggan' : list[i - 1];
                final value = i == 0 ? '' : name;
                final selected = (widget.selected ?? '') == value;
                return GestureDetector(
                  onTap: () => Navigator.pop(context, value),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? AppPalette.primary
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppPalette.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: i == 0
                              ? const Icon(
                                  Icons.groups_rounded,
                                  size: 20,
                                  color: AppPalette.primary,
                                )
                              : Text(
                                  name.characters.first.toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: AppFont.w800,
                                    color: AppPalette.primary,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: selected
                              ? AppPalette.primary
                              : AppPalette.muted,
                        ),
                      ],
                    ),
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
