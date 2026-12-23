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
                    crossAxisAlignment: CrossAxisAlignment.center,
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
    final grouped = <String, List<Pengeluaran>>{};
    for (final e in expenses) {
      grouped.putIfAbsent(_dayLabel(e.tanggal.toLocal()), () => []).add(e);
    }

    return AppScaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left, size: 30),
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
      body: LayoutBuilder(
        builder: (context, constraints) => RefreshIndicator(
          onRefresh: _load,
          color: AppPalette.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              if (provider.isLoading && provider.expenses.isEmpty)
                const ManagementListSkeleton(
                  showSearch: false,
                  grouped: true,
                  itemCount: 4,
                )
              else if (expenses.isEmpty)
                SizedBox(
                  height: constraints.maxHeight - 38,
                  child: const Center(
                    child: EmptyStateWidget.pengeluaran(
                      imagePath: 'assets/laporan/ic_pengeluaran.webp',
                      imageWidth: 150,
                      title: 'Belum ada pengeluaran',
                      message: 'Tidak ada pengeluaran pada periode ini.',
                    ),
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
      ),
    );
  }

  Widget _expenseCard(Pengeluaran e, AuthProvider auth) {
    final category = e.isPayrollSource ? 'Payroll' : e.kategoriNama;
    final date = DateFormat(
      'd MMM yyyy, HH:mm',
      'id',
    ).format(e.tanggal.toLocal());
    final accent = e.isPayrollSource ? AppPalette.primary : AppPalette.danger;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEDEFF3)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openDetail(e),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Baris 1: kategori. Tanggal ada di sudut kanan atas (Positioned).
                    Padding(
                      // Sisakan ruang agar chip tidak menabrak tanggal.
                      padding: const EdgeInsets.only(right: 124),
                      child: Row(
                        children: [
                          if (category.isNotEmpty)
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppPalette.primarySoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: AppFont.w700,
                                    color: AppPalette.primary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Baris 2: nama pengeluaran (sampai 2 baris) dan nominal.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            e.nama,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: AppFont.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '-${CurrencyFormatter.formatToRupiah(e.total)}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w800,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 14,
                right: 16,
                child: Text(
                  date,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppPalette.muted,
                  ),
                ),
              ),
            ],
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
          icon: const Icon(Icons.chevron_left, size: 30),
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
