part of '../inventory_adjust_stock_screen.dart';

class _InventoryAdjustmentSuccessScreen extends StatelessWidget {
  const _InventoryAdjustmentSuccessScreen({
    required this.data,
    required this.inspectedCount,
    required this.matchedCount,
    required this.defaultReason,
    required this.reasons,
  });
  final Map<String, dynamic> data;
  final int inspectedCount;
  final int matchedCount;
  final String? defaultReason;
  final Map<String, String> reasons;

  @override
  Widget build(BuildContext context) {
    final items = List<Map<String, dynamic>>.from(data['items'] ?? const []);
    final adjustedItems = items
        .where(
          (item) =>
              _stockDifference(
                (item['stock_after'] as num?)?.toDouble() ?? 0,
                (item['stock_before'] as num?)?.toDouble() ?? 0,
              ) !=
              0,
        )
        .toList();
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const InventoryStockOpnameHistoryScreen(),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  foregroundColor: AppPalette.primary,
                  side: const BorderSide(color: AppPalette.primaryBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text(
                  'LIHAT RIWAYAT PENYESUAIAN',
                  style: TextStyle(fontSize: 12, fontWeight: AppFont.w700),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _finishToInventory(context),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text('SELESAI'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8F8EF),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: const BoxDecoration(
                          color: Color(0xFF22B573),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Penyesuaian Stok Berhasil',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: AppFont.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Stok sistem sudah diperbarui sesuai hasil pemeriksaan fisik.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    data['reference']?.toString() ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              decoration: BoxDecoration(
                color: AppPalette.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  _resultMetric(
                    'Diperiksa',
                    inspectedCount,
                    Icons.fact_check_outlined,
                  ),
                  _resultDivider(),
                  _resultMetric(
                    'Sesuai',
                    matchedCount,
                    Icons.check_circle_outline_rounded,
                  ),
                  _resultDivider(),
                  _resultMetric(
                    'Disesuaikan',
                    adjustedItems.length,
                    Icons.tune_rounded,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Barang yang Disesuaikan',
                    style: TextStyle(fontSize: 16, fontWeight: AppFont.w800),
                  ),
                ),
                Text(
                  '${adjustedItems.length} barang',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
            if (defaultReason != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.notes_rounded,
                      size: 17,
                      color: AppPalette.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Alasan: $defaultReason',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            ...List.generate(adjustedItems.length, (index) {
              final item = adjustedItems[index];
              final difference = (item['difference'] as num?)?.toDouble() ?? 0;
              final reason = reasons[item['item_id']?.toString()];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEEF0F3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppPalette.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        size: 20,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['name']?.toString() ?? '-',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_displayQuantity(item['stock_before'])} menjadi ${_displayQuantity(item['stock_after'])} ${item['unit']}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppPalette.muted,
                            ),
                          ),
                          if (reason != null && reason != defaultReason) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Alasan: $reason',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppPalette.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: difference > 0
                              ? const Color(0xFFE8F8EF)
                              : const Color(0xFFFFEDEE),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${difference > 0 ? '+' : ''}${_displayQuantity(difference)} ${item['unit']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            color: difference > 0
                                ? const Color(0xFF20A66A)
                                : AppPalette.danger,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _resultMetric(String label, int value, IconData icon) => Expanded(
    child: Column(
      children: [
        Icon(icon, size: 19, color: Colors.white.withValues(alpha: .88)),
        const SizedBox(height: 6),
        Text(
          '$value',
          style: const TextStyle(
            fontSize: 21,
            color: Colors.white,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withValues(alpha: .82),
          ),
        ),
      ],
    ),
  );

  Widget _resultDivider() => Container(
    width: 1,
    height: 54,
    color: Colors.white.withValues(alpha: .25),
  );

  void _finishToInventory(BuildContext context) {
    var routesToClose = 2;
    Navigator.popUntil(context, (_) => routesToClose-- <= 0);
  }

  String _displayQuantity(dynamic raw) {
    final value = (raw as num?)?.toDouble() ?? 0;
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value
              .toStringAsFixed(3)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
  }
}
