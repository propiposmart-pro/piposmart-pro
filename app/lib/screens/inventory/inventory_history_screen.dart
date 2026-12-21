import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/inventory_quantity_formatter.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/report/deposit/deposit_period_filter_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class InventoryHistoryScreen extends StatefulWidget {
  const InventoryHistoryScreen({super.key, required this.item});
  final Map<String, dynamic> item;

  @override
  State<InventoryHistoryScreen> createState() => _InventoryHistoryScreenState();
}

class _InventoryHistoryScreenState extends State<InventoryHistoryScreen> {
  List<Map<String, dynamic>> _rows = const [];
  String _filter = 'all';
  DateTime? _startDate;
  DateTime? _endDate;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await context.read<InventoryProvider>().fetchMovements(
        widget.item['id'].toString(),
      );
      if (mounted) setState(() => _rows = rows);
    } catch (_) {
      if (mounted) setState(() => _error = 'Riwayat stok gagal dimuat.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Builder(builder: _buildContent);

  Widget _buildContent(BuildContext context) {
    final rows = _rows.where((row) {
      final typeMatches = _filter == 'all' || row['type'] == _filter;
      if (!typeMatches) return false;
      if (_startDate == null || _endDate == null) return true;
      final date = _parseDate(row['created_at']);
      if (date == null) return false;
      final start = DateTime(
        _startDate!.year,
        _startDate!.month,
        _startDate!.day,
      );
      final endExclusive = DateTime(
        _endDate!.year,
        _endDate!.month,
        _endDate!.day + 1,
      );
      return !date.isBefore(start) && date.isBefore(endExclusive);
    }).toList();
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _back(context),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Riwayat',
                      style: TextStyle(fontSize: 20, fontWeight: AppFont.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Filter tanggal',
                    onPressed: _showDateFilter,
                    style: IconButton.styleFrom(
                      side: BorderSide(
                        color: _startDate == null
                            ? const Color(0xFFE9EAEC)
                            : AppPalette.primaryBorder,
                      ),
                      backgroundColor: _startDate == null
                          ? Colors.white
                          : AppPalette.primarySoft,
                    ),
                    icon: Badge(
                      isLabelVisible: _startDate != null,
                      smallSize: 7,
                      backgroundColor: AppPalette.primary,
                      child: Icon(
                        Icons.filter_list_rounded,
                        size: 21,
                        color: _startDate == null
                            ? AppPalette.ink
                            : AppPalette.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 18),
              padding: const EdgeInsets.all(4),
              decoration: AppDecorations.card(radius: 12, shadow: const []),
              child: Row(
                children: [
                  _tab('all', 'Semua'),
                  _tab('in', 'Masuk'),
                  _tab('out', 'Keluar'),
                ],
              ),
            ),
            if (_startDate != null && _endDate != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppPalette.primaryBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.date_range_outlined,
                        size: 18,
                        color: AppPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${DateFormat('d MMM yyyy', 'id_ID').format(_startDate!)} – '
                          '${DateFormat('d MMM yyyy', 'id_ID').format(_endDate!)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppPalette.ink,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hapus filter tanggal',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _startDate = null;
                          _endDate = null;
                        }),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Expanded(
              child: _loading
                  ? const InventoryShimmer(itemCount: 5)
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 42,
                            color: AppPalette.muted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: const TextStyle(color: AppPalette.muted),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    )
                  : rows.isEmpty
                  ? InventoryEmptyState(
                      icon: _filter == 'all' && _startDate == null
                          ? Icons.history_rounded
                          : Icons.filter_alt_off_rounded,
                      title: _filter == 'all' && _startDate == null
                          ? 'Belum ada riwayat stok'
                          : 'Riwayat tidak ditemukan',
                      subtitle: _filter == 'all' && _startDate == null
                          ? 'Setiap perubahan stok barang ini akan tercatat di sini.'
                          : 'Coba pilih jenis transaksi atau rentang tanggal yang lain.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) => _movement(rows[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(String value, String label) => Expanded(
    child: InkWell(
      onTap: () => setState(() => _filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _filter == value
              ? const Color(0xFFFFEEE8)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: _filter == value ? AppFont.w700 : AppFont.w500,
            color: _filter == value ? AppPalette.primary : AppPalette.muted,
          ),
        ),
      ),
    ),
  );

  Widget _movement(Map<String, dynamic> row) {
    final type = row['type']?.toString() ?? '';
    final isInitial = type == 'initial';
    final isIn = type == 'in' || isInitial;
    final isOut = type == 'out';
    final color = isIn
        ? const Color(0xFF22B573)
        : isOut
        ? AppPalette.danger
        : const Color(0xFF4385F5);
    final title = isInitial
        ? 'Stok Awal'
        : isIn
        ? 'Stok Masuk'
        : isOut
        ? 'Stok Keluar'
        : 'Sesuaikan Stok';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.card(radius: 14, shadow: const []),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: .12),
            child: Icon(
              isIn
                  ? Icons.arrow_downward_rounded
                  : isOut
                  ? Icons.arrow_upward_rounded
                  : Icons.sync_alt_rounded,
              size: 17,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
                Text(
                  _date(row['created_at']),
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
                Text(
                  'Oleh ${_actorName(row)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.muted,
                    fontWeight: AppFont.w600,
                  ),
                ),
                if (((row['purchase_total'] as num?)?.toDouble() ?? 0) > 0)
                  Text(
                    'Pembelian ${_rupiah((row['purchase_total'] as num).toDouble())}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.primary,
                      fontWeight: AppFont.w600,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            formatInventoryMovementAmount(
              row,
              fallbackUnit: widget.item['unit']?.toString() ?? '',
            ),
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _actorName(Map<String, dynamic> row) {
    final name = row['actor_name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Sistem' : name;
  }

  String _rupiah(double value) =>
      'Rp${NumberFormat.decimalPattern('id_ID').format(value.round())}';

  String _date(dynamic raw) {
    final date = _parseDate(raw);
    return date == null
        ? '-'
        : DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(date);
  }

  DateTime? _parseDate(dynamic raw) =>
      DateTime.tryParse(raw?.toString() ?? '')?.toLocal();

  Future<void> _showDateFilter() async {
    final today = DateTime.now();
    final initialRange = DateTimeRange(
      start: _startDate ?? today.subtract(const Duration(days: 6)),
      end: _endDate ?? today,
    );
    final range = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DepositPeriodFilterSheet(initialRange: initialRange),
    );
    if (range == null || !mounted) return;
    setState(() {
      _startDate = range.start;
      _endDate = range.end;
    });
  }
}

Widget _back(BuildContext context) => InkWell(
  onTap: () => Navigator.pop(context),
  child: Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE9EAEC)),
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.chevron_left_rounded, size: 26),
  ),
);
