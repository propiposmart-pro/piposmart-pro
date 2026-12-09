part of '../inventory_stock_opname_history_screen.dart';

extension _InventoryStockOpnamePresentational
    on _InventoryStockOpnameHistoryScreenState {
  Widget _summaryPanel(List<_OpnameSession> sessions) {
    final inspected = sessions.fold<int>(
      0,
      (total, session) => total + session.inspectedCount,
    );
    final adjusted = sessions.fold<int>(
      0,
      (total, session) => total + session.adjustedCount,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Pemeriksaan',
            style: TextStyle(fontSize: 13, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryMetric(
                '${sessions.length}',
                'Kegiatan',
                Icons.event_note_outlined,
              ),
              _summaryDivider(),
              _summaryMetric(
                '$inspected',
                'Barang diperiksa',
                Icons.inventory_2_outlined,
              ),
              _summaryDivider(),
              _summaryMetric('$adjusted', 'Disesuaikan', Icons.tune_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric(String value, String label, IconData icon) => Expanded(
    child: Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: AppPalette.primary),
        ),
        const SizedBox(height: 7),
        Text(
          value,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 9, color: AppPalette.muted),
        ),
      ],
    ),
  );

  Widget _summaryDivider() =>
      Container(width: 1, height: 54, color: AppPalette.primaryBorder);

  Widget _sessionCard(_OpnameSession session) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xFFEDEFF3)),
    ),
    child: InkWell(
      onTap: () => _showDetail(session),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.fact_check_outlined,
                    color: AppPalette.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat(
                          'd MMMM yyyy',
                          'id_ID',
                        ).format(session.createdAt),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormat('HH:mm').format(session.createdAt)} • ${session.actorName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppPalette.muted,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(11, 8, 9, 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${session.inspectedCount} barang diperiksa',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppPalette.muted,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: session.adjustedCount > 0
                          ? AppPalette.primarySoft
                          : const Color(0xFFEAF8F2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      session.adjustedCount > 0
                          ? '${session.adjustedCount} disesuaikan'
                          : 'Semua sesuai',
                      style: TextStyle(
                        fontSize: 9,
                        color: session.adjustedCount > 0
                            ? AppPalette.primary
                            : const Color(0xFF16845B),
                        fontWeight: AppFont.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  String get _rangeLabel => _startDate != null && _endDate != null
      ? ReportExportBuilder.formatDateRange(_startDate!, _endDate!)
      : 'Semua Periode';

  Widget _activeDateFilter() => Container(
    margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
    decoration: BoxDecoration(
      color: AppPalette.primarySoft,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: AppPalette.primaryBorder),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.date_range_outlined,
          size: 18,
          color: AppPalette.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'FILTER TANGGAL AKTIF',
                style: TextStyle(
                  fontSize: 9,
                  color: AppPalette.primary,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _rangeLabel,
                style: const TextStyle(fontSize: 11, fontWeight: AppFont.w600),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Hapus filter',
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() {
            _startDate = null;
            _endDate = null;
          }),
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ],
    ),
  );

  Widget _itemDetail(Map<String, dynamic> item) {
    final before = (item['stock_before'] as num?)?.toDouble() ?? 0;
    final after = (item['stock_after'] as num?)?.toDouble() ?? 0;
    final changed = (after - before).abs() > .0005;
    final unit = item['item_unit']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEDEFF3)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              size: 18,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['item_name']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_qty(before)} → ${_qty(after)} $unit',
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
                if ((item['specific_reason']?.toString().trim() ?? '')
                    .isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Alasan: ${item['specific_reason']}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppPalette.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            changed
                ? '${after > before ? '+' : ''}${_qty(after - before)} $unit'
                : 'Sesuai',
            style: TextStyle(
              fontSize: 10,
              fontWeight: AppFont.w700,
              color: changed ? AppPalette.primary : const Color(0xFF20A66A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailMeta(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(icon, size: 17, color: AppPalette.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 9, color: AppPalette.muted),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, fontWeight: AppFont.w700),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
