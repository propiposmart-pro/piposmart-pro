part of '../inventory_update_stock_screen.dart';

extension _InventoryUpdateStockScreenSheets
    on _InventoryUpdateStockScreenState {
  Widget _buildInlineSuccessSheet({
    required Map<String, dynamic> item,
    required String type,
    required double displayQuantity,
    required String displayUnit,
    required double before,
    required double after,
    required VoidCallback onDone,
  }) {
    final isIncoming = type == 'in';
    final unit = item['unit']?.toString() ?? '';
    final accent = isIncoming ? const Color(0xFF22B573) : AppPalette.danger;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE4E7EB),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 66,
              height: 66,
              decoration: const BoxDecoration(
                color: Color(0xFFE8F8EF),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: Color(0xFF22B573),
                  child: Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 13),
            const Text(
              'Update Stok Berhasil',
              style: TextStyle(fontSize: 19, fontWeight: AppFont.w800),
            ),
            const SizedBox(height: 3),
            const Text(
              'Perubahan stok berhasil disimpan.',
              style: TextStyle(fontSize: 11, color: AppPalette.muted),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: AppDecorations.card(radius: 16, shadow: const []),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? '-',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item['category_name']?.toString() ?? 'Tanpa kategori',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: Color(0xFFEEF0F3)),
                  ),
                  _confirmationRow('Stok sebelumnya', '${_qty(before)} $unit'),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    isIncoming ? 'Stok masuk' : 'Stok keluar',
                    '${isIncoming ? '+' : '-'}${_qty(displayQuantity)} $displayUnit',
                    valueColor: accent,
                  ),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    'Stok sekarang',
                    '${_qty(after)} $unit',
                    valueColor: accent,
                    emphasized: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onDone,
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
          ],
        ),
      ),
    );
  }

  Widget _buildInlineConfirmationSheet({
    required Map<String, dynamic> item,
    required String type,
    required double quantity,
    required double displayQuantity,
    required String displayUnit,
    required double before,
    required double after,
    required String note,
    required double? purchaseTotal,
    required bool saving,
    required VoidCallback onBack,
    required Future<void> Function() onSubmit,
  }) {
    final isIncoming = type == 'in';
    final unit = item['unit']?.toString() ?? '';
    final accent = isIncoming ? const Color(0xFF22B573) : AppPalette.danger;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE4E7EB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                IconButton(
                  onPressed: saving ? null : onBack,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF5F6F8),
                  ),
                  icon: const Icon(Icons.chevron_left, size: 30),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Konfirmasi Update Stok',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Pastikan perubahan berikut sudah benar.',
                        style: TextStyle(fontSize: 11, color: AppPalette.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: AppDecorations.card(radius: 16, shadow: const []),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? '-',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item['category_name']?.toString() ?? 'Tanpa kategori',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: Color(0xFFEEF0F3)),
                  ),
                  _confirmationRow('Stok saat ini', '${_qty(before)} $unit'),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    isIncoming ? 'Stok masuk' : 'Stok keluar',
                    '${isIncoming ? '+' : '-'}${_qty(displayQuantity)} $displayUnit',
                    valueColor: accent,
                  ),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    'Stok setelah update',
                    '${_qty(after)} $unit',
                    valueColor: accent,
                    emphasized: true,
                  ),
                  if (isIncoming &&
                      purchaseTotal != null &&
                      purchaseTotal > 0) ...[
                    const SizedBox(height: 11),
                    _confirmationRow(
                      'Harga pembelian',
                      'Rp${NumberFormat.decimalPattern('id_ID').format(purchaseTotal)}',
                    ),
                    const SizedBox(height: 11),
                    _confirmationRow(
                      'Harga per $unit',
                      'Rp${NumberFormat.decimalPattern('id_ID').format(purchaseTotal / quantity)}',
                    ),
                  ],
                  if (note.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: Color(0xFFEEF0F3)),
                    ),
                    const Text(
                      'Catatan',
                      style: TextStyle(fontSize: 10, color: AppPalette.muted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      note,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w600,
                        color: AppPalette.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: saving ? null : onSubmit,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Text(saving ? 'MENYIMPAN...' : 'KONFIRMASI UPDATE STOK'),
            ),
          ],
        ),
      ),
    );
  }
}
