import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/pengeluaran_model.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:piposmart_pro/providers/pengeluaran_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_filter_parts.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'pengeluaran_form_screen.dart';
import 'pengeluaran_item_detail_screen.dart';

/// Daftar Pengeluaran (desain Piposmart Pro): kartu total, daftar per hari,
/// menu ⋯ tiap item, dan filter tanggal + kategori.
class PengeluaranListScreen extends StatefulWidget {
  const PengeluaranListScreen({super.key});

  @override
  State<PengeluaranListScreen> createState() => _PengeluaranListScreenState();
}

class _PengeluaranListScreenState extends State<PengeluaranListScreen> {
  InventoryDateRange _range = InventoryDateRange.fromQuick('month');
  String? _kategoriId;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      if (context.read<AuthProvider>().canAccess('pengeluaran', 'read')) {
        _load();
        context.read<KategoriPengeluaranProvider>().fetchKategoriPengeluaran();
      }
    });
  }

  Future<void> _load() {
    final now = DateTime.now();
    final start = _range.start ?? DateTime(2020);
    final end = _range.end ?? now;
    final fmt = DateFormat('yyyy-MM-dd');
    return context.read<PengeluaranProvider>().fetchExpenses(
      start: fmt.format(start),
      end: fmt.format(end),
    );
  }

  Future<void> _showFilter() async {
    var range = _range;
    var kategoriId = _kategoriId;
    final kategori = context.read<KategoriPengeluaranProvider>().kategoriList;
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter Pengeluaran',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.pop(ctx),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE9ECEF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close_rounded, size: 16),
                        ),
                      ),
                    ],
                  ),
                  InventoryDateRangeFields(
                    value: range,
                    onChanged: (v) => setLocal(() => range = v),
                  ),
                  inventoryFilterLabel('Kategori'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFD5DAE0)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: kategoriId,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        hint: const Text(
                          'Pilih Kategori',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFFADB5BD),
                          ),
                        ),
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppPalette.ink,
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Semua Kategori'),
                          ),
                          for (final k in kategori)
                            DropdownMenuItem<String?>(
                              value: k.id,
                              child: Text(k.kategori),
                            ),
                        ],
                        onChanged: (v) => setLocal(() => kategoriId = v),
                      ),
                    ),
                  ),
                  inventoryFilterActions(
                    hasFilter: !range.isEmpty || kategoriId != null,
                    onReset: () {
                      if (range.isEmpty && kategoriId == null) {
                        Navigator.pop(ctx);
                        return;
                      }
                      setLocal(() {
                        range = const InventoryDateRange();
                        kategoriId = null;
                      });
                    },
                    onApply: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      _range = range;
      _kategoriId = kategoriId;
    });
    await _load();
  }

  Future<void> _openForm([Pengeluaran? item]) async {
    HapticFeedback.lightImpact();
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PengeluaranFormScreen(item: item)),
    );
    if (changed == true && mounted) await _load();
  }

  Future<void> _openDetail(Pengeluaran item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PengeluaranItemDetailScreen(item: item),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _delete(Pengeluaran item) async {
    if (item.isPayrollSource) {
      CustomToast.show(
        context,
        message: 'Pengeluaran dari Penggajian dihapus dari menu Penggajian.',
        isError: true,
      );
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        icon: const Icon(
          Icons.error_outline_rounded,
          color: AppPalette.danger,
          size: 38,
        ),
        content: const Text(
          'Apakah Anda yakin untuk menghapus pengeluaran ini?',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batalkan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
            child: const Text('Iya'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final res = await context.read<PengeluaranProvider>().deleteExpense(
      item.id,
    );
    if (!mounted) return;
    CustomToast.show(
      context,
      message: res['success'] == true
          ? 'Pengeluaran dihapus'
          : res['message']?.toString() ?? 'Gagal menghapus',
      isError: res['success'] != true,
    );
    if (res['success'] == true) await _load();
  }

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return 'Hari Ini';
    if (day == today.subtract(const Duration(days: 1))) return 'Kemarin';
    return DateFormat('EEEE, d MMMM yyyy', 'id').format(day);
  }

  String get _rangeLabel {
    final fmt = DateFormat('d MMM yyyy', 'id');
    return switch (_range.quick) {
      'today' => 'Hari ini',
      'week' => 'Minggu ini',
      'month' => 'Bulan ini',
      _ =>
        _range.isEmpty
            ? 'Semua waktu'
            : '${_range.start == null ? '…' : fmt.format(_range.start!)} – ${_range.end == null ? '…' : fmt.format(_range.end!)}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final canRead = context.select<AuthProvider, bool>(
      (a) => a.canAccess('pengeluaran', 'read'),
    );
    if (!canRead) return const _ExpenseAccessDenied();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAccess('pengeluaran', 'create');
    final provider = context.watch<PengeluaranProvider>();
    final expenses =
        provider.expenses
            .where((e) => _kategoriId == null || e.kategoriId == _kategoriId)
            .toList()
          ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final total = expenses.fold<double>(0, (sum, e) => sum + e.total);
    final grouped = <String, List<Pengeluaran>>{};
    for (final e in expenses) {
      grouped.putIfAbsent(_dayLabel(e.tanggal.toLocal()), () => []).add(e);
    }
    final kategoriNama = _kategoriId == null
        ? null
        : context
              .watch<KategoriPengeluaranProvider>()
              .kategoriList
              .where((k) => k.id == _kategoriId)
              .map((k) => k.kategori)
              .firstOrNull;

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
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppPalette.ink,
        ),
        title: const Text(
          'Pengeluaran',
          style: TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Filter',
            onPressed: _showFilter,
            icon: const Icon(Icons.tune_rounded, color: AppPalette.ink),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: canCreate
          ? SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                color: Colors.white,
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () => _openForm(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Tambah Pengeluaran',
                      style: TextStyle(fontSize: 15, fontWeight: AppFont.w700),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppPalette.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            _totalCard(total, kategoriNama),
            const SizedBox(height: 16),
            if (provider.isLoading && provider.expenses.isEmpty)
              const ManagementListSkeleton(
                showSearch: false,
                grouped: true,
                itemCount: 4,
              )
            else if (expenses.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 30),
                child: EmptyStateWidget.pengeluaran(
                  imagePath: 'assets/laporan/ic_pengeluaran.webp',
                  imageWidth: 150,
                  title: 'Belum ada pengeluaran',
                  message: 'Tidak ada pengeluaran pada periode ini.',
                ),
              )
            else
              for (final entry in grouped.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 2),
                  child: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                for (final e in entry.value) _expenseCard(e, auth),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  Widget _totalCard(double total, String? kategoriNama) => Container(
    padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE2283A), AppPalette.primary],
      ),
      boxShadow: [
        BoxShadow(
          color: AppPalette.primary.withValues(alpha: 0.25),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      children: [
        const Text(
          'Total Pengeluaran',
          style: TextStyle(fontSize: 12.5, color: Colors.white70),
        ),
        const SizedBox(height: 4),
        FittedBox(
          child: Text(
            CurrencyFormatter.formatToRupiah(total),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: AppFont.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [_rangeLabel, ?kategoriNama].join(' · '),
          style: const TextStyle(fontSize: 11.5, color: Colors.white70),
        ),
      ],
    ),
  );

  Widget _expenseCard(Pengeluaran e, AuthProvider auth) {
    final category = e.isPayrollSource ? 'Payroll' : e.kategoriNama;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openDetail(e),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Menu',
                      color: Colors.white,
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: AppPalette.muted,
                      ),
                      onSelected: (v) {
                        if (v == 'detail') _openDetail(e);
                        if (v == 'edit') _openForm(e);
                        if (v == 'delete') _delete(e);
                      },
                      itemBuilder: (_) => [
                        _menuItem(
                          'detail',
                          Icons.remove_red_eye_outlined,
                          'Lihat Pengeluaran',
                        ),
                        if (!e.isPayrollSource &&
                            auth.canAccess('pengeluaran', 'update'))
                          _menuItem(
                            'edit',
                            Icons.edit_outlined,
                            'Edit Pengeluaran',
                          ),
                        if (!e.isPayrollSource &&
                            auth.canAccess('pengeluaran', 'delete'))
                          _menuItem(
                            'delete',
                            Icons.delete_outline_rounded,
                            'Hapus Pengeluaran',
                            danger: true,
                          ),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w700,
                                color: AppPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat(
                                'd MMM yyyy, HH:mm',
                                'id',
                              ).format(e.tanggal.toLocal()),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-${CurrencyFormatter.formatToRupiah(e.total)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: AppFont.w700,
                              color: AppPalette.danger,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppPalette.primarySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              category,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: AppFont.w600,
                                color: AppPalette.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label, {
    bool danger = false,
  }) => PopupMenuItem(
    value: value,
    height: 40,
    child: Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: danger ? AppPalette.danger : AppPalette.ink,
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: danger ? AppPalette.danger : AppPalette.ink,
          ),
        ),
      ],
    ),
  );
}

class _ExpenseAccessDenied extends StatelessWidget {
  const _ExpenseAccessDenied();

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
        title: const Text('Pengeluaran'),
        centerTitle: true,
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 52,
                color: AppPalette.primary,
              ),
              SizedBox(height: 16),
              Text(
                'Akses pengeluaran tidak tersedia',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 17,
                  fontWeight: AppFont.w800,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Minta pemilik outlet memberikan izin Lihat pada modul Pengeluaran.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppPalette.muted, height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
