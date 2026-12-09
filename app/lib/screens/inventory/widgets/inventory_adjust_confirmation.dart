part of '../inventory_adjust_stock_screen.dart';

class _InventoryAdjustmentConfirmationScreen extends StatefulWidget {
  const _InventoryAdjustmentConfirmationScreen({
    required this.changes,
    required this.inspected,
    required this.inspectedCount,
    required this.matchedCount,
  });
  final List<_AdjustmentDraft> changes;
  final List<_AdjustmentDraft> inspected;
  final int inspectedCount;
  final int matchedCount;

  @override
  State<_InventoryAdjustmentConfirmationScreen> createState() =>
      _InventoryAdjustmentConfirmationScreenState();
}

class _InventoryAdjustmentConfirmationScreenState
    extends State<_InventoryAdjustmentConfirmationScreen> {
  bool _loading = false;
  String? _defaultReason;
  final Map<String, String> _reasons = {};

  @override
  Widget build(BuildContext context) {
    final employee = context.watch<AppProvider>().userName ?? '-';
    final missingReasonCount = _defaultReason == null
        ? widget.changes.length - _reasonsFilledCount()
        : 0;
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _loading ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    foregroundColor: AppPalette.ink,
                    side: const BorderSide(color: Color(0xFFD9DDE3)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text('BATAL'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    _loading
                        ? 'MENYIMPAN...'
                        : missingReasonCount > 0
                        ? 'ISI ALASAN'
                        : 'SESUAIKAN STOK',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: Row(
                children: [
                  _back(context),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Review Penyesuaian',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Pastikan perubahan stok sudah benar',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ringkasan Pemeriksaan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _summaryCard(
                        'Diperiksa',
                        widget.inspectedCount,
                        Icons.fact_check_outlined,
                        AppPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      _summaryCard(
                        'Sesuai',
                        widget.matchedCount,
                        Icons.check_circle_outline_rounded,
                        AppPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      _summaryCard(
                        'Perlu diubah',
                        widget.changes.length,
                        Icons.compare_arrows_rounded,
                        AppPalette.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEEF0F3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: AppPalette.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Diperiksa oleh',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppPalette.muted,
                                ),
                              ),
                              Text(
                                employee,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: AppFont.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          DateFormat(
                            'd MMM yyyy',
                            'id_ID',
                          ).format(DateTime.now()),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.changes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      child: InkWell(
                        onTap: () => _pickReason('', applyToAll: true),
                        borderRadius: BorderRadius.circular(13),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _defaultReason == null
                                ? Colors.white
                                : AppPalette.primarySoft,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: _defaultReason == null
                                  ? const Color(0xFFE6EAF0)
                                  : AppPalette.primaryBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: _defaultReason == null
                                      ? const Color(0xFFF3F5F7)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.done_all_rounded,
                                  size: 19,
                                  color: AppPalette.primary,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Alasan umum',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: AppFont.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _defaultReason ??
                                          'Pilih sekali untuk seluruh barang yang perlu diubah',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _defaultReason == null
                                            ? AppPalette.muted
                                            : AppPalette.primary,
                                        fontWeight: _defaultReason == null
                                            ? AppFont.w500
                                            : AppFont.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppPalette.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: widget.changes.isEmpty
                        ? const _AllStockMatchedState()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                            itemCount: widget.changes.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, index) =>
                                _change(widget.changes[index]),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(String label, int value, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppPalette.primaryBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(height: 7),
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                  color: AppPalette.primary,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: AppPalette.muted),
              ),
            ],
          ),
        ),
      );

  Widget _change(_AdjustmentDraft draft) {
    final before = (draft.item['stock'] as num?)?.toDouble() ?? 0;
    final difference = _stockDifference(draft.physicalStock, before);
    final positive = difference > 0;
    final id = draft.item['id'].toString();
    final unit = draft.item['unit']?.toString() ?? '';
    final overrideReason = _reasons[id];
    final reason = overrideReason ?? _defaultReason;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0F0F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  Icons.inventory_2_outlined,
                  size: 20,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  draft.item['name']?.toString() ?? '-',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Stok sistem ${_q(before)} $unit • Hasil hitung ${_q(draft.physicalStock)} $unit',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (positive ? AppPalette.primary : AppPalette.danger)
                          .withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${positive ? 'Tambah' : 'Kurangi'} ${_q(difference.abs())} $unit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w800,
                        color: positive
                            ? AppPalette.primary
                            : AppPalette.danger,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Alasan khusus (opsional)',
            style: TextStyle(fontSize: 11, fontWeight: AppFont.w700),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _pickReason(id),
            borderRadius: BorderRadius.circular(10),
            child: InputDecorator(
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF7F8FA),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                suffixIcon: overrideReason == null
                    ? const Icon(Icons.keyboard_arrow_down_rounded, size: 20)
                    : IconButton(
                        tooltip: 'Gunakan alasan umum',
                        onPressed: () => setState(() => _reasons.remove(id)),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE8EBEF)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE8EBEF)),
                ),
              ),
              child: Text(
                overrideReason ??
                    (_defaultReason != null
                        ? 'Mengikuti: $_defaultReason'
                        : 'Pilih alasan khusus'),
                style: TextStyle(
                  fontSize: 12,
                  color: reason == null ? AppPalette.muted : AppPalette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _reasonsFilledCount() => widget.changes
      .where((draft) => _reasons[draft.item['id'].toString()] != null)
      .length;

  Future<void> _pickReason(String itemID, {bool applyToAll = false}) async {
    const reasons = [
      'Tumpah',
      'Penyusutan cairan',
      'Takaran berlebih saat mencuci',
      'Barang rusak',
      'Kesalahan pencatatan',
      'Lainnya',
    ];
    final currentReason = applyToAll ? _defaultReason : _reasons[itemID];
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              10,
              18,
              MediaQuery.viewPaddingOf(sheetContext).bottom + 16,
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
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppPalette.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.assignment_outlined,
                        size: 21,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            applyToAll ? 'Alasan Umum' : 'Alasan Khusus',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: AppFont.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            applyToAll
                                ? 'Berlaku untuk seluruh barang yang perlu diubah.'
                                : 'Hanya berlaku untuk barang ini.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFF5F6F8),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ...reasons.map((reason) {
                  final active = reason == 'Lainnya'
                      ? currentReason != null &&
                            !reasons
                                .take(reasons.length - 1)
                                .contains(currentReason)
                      : currentReason == reason;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => Navigator.pop(sheetContext, reason),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppPalette.primarySoft
                              : const Color(0xFFFAFBFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? AppPalette.primaryBorder
                                : const Color(0xFFE9EDF2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : const Color(0xFFF1F4F7),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                _reasonIcon(reason),
                                size: 17,
                                color: active
                                    ? AppPalette.primary
                                    : AppPalette.muted,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                reason,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: active
                                      ? AppFont.w700
                                      : AppFont.w500,
                                ),
                              ),
                            ),
                            Icon(
                              active
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 20,
                              color: active
                                  ? AppPalette.primary
                                  : AppPalette.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      var resolvedReason = selected;
      if (selected == 'Lainnya') {
        // Wait until the picker route is fully removed before presenting the
        // custom input sheet. Two modal transitions in one frame can leave
        // inherited-widget dependents attached while Flutter unmounts it.
        await WidgetsBinding.instance.endOfFrame;
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        final isCurrentCustom =
            currentReason != null &&
            !reasons.take(reasons.length - 1).contains(currentReason);
        final customReason = await _inputCustomReason(
          initialValue: isCurrentCustom ? currentReason : null,
          applyToAll: applyToAll,
        );
        if (customReason == null || !mounted) return;
        resolvedReason = customReason;
      }
      setState(() {
        if (applyToAll) {
          _defaultReason = resolvedReason;
        } else {
          _reasons[itemID] = resolvedReason;
        }
      });
    }
  }

  Future<String?> _inputCustomReason({
    required bool applyToAll,
    String? initialValue,
  }) => showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: _CustomReasonSheet(
        applyToAll: applyToAll,
        initialValue: initialValue,
      ),
    ),
  );

  IconData _reasonIcon(String reason) => switch (reason) {
    'Tumpah' => Icons.water_drop_outlined,
    'Penyusutan cairan' => Icons.opacity_rounded,
    'Takaran berlebih saat mencuci' => Icons.local_laundry_service_outlined,
    'Barang rusak' => Icons.broken_image_outlined,
    'Kesalahan pencatatan' => Icons.edit_note_rounded,
    _ => Icons.more_horiz_rounded,
  };

  Future<void> _submit() async {
    final missingReasons = widget.changes.where(
      (draft) =>
          _reasons[draft.item['id'].toString()] == null &&
          _defaultReason == null,
    );
    if (missingReasons.isNotEmpty) {
      CustomToast.show(
        context,
        message:
            'Lengkapi alasan untuk ${missingReasons.length} barang yang perlu diubah.',
        isError: true,
      );
      return;
    }
    setState(() => _loading = true);
    final result = await context.read<InventoryProvider>().reconcileStock(
      widget.inspected
          .map(
            (draft) => {
              'item_id': draft.item['id'],
              'physical_stock': draft.physicalStock,
              if (_reasons[draft.item['id'].toString()] != null &&
                  _reasons[draft.item['id'].toString()] != _defaultReason)
                'note': _reasons[draft.item['id'].toString()],
            },
          )
          .toList(),
      defaultReason: _defaultReason ?? 'Sesuaikan Stok',
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (result == null) {
      CustomToast.show(
        context,
        message:
            context.read<InventoryProvider>().error ??
            'Sesuaikan Stok gagal disimpan',
        isError: true,
      );
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _InventoryAdjustmentSuccessScreen(
          data: result,
          inspectedCount: widget.inspectedCount,
          matchedCount: widget.matchedCount,
          defaultReason: _defaultReason,
          reasons: Map.unmodifiable({
            for (final draft in widget.changes)
              draft.item['id'].toString():
                  _reasons[draft.item['id'].toString()] ?? _defaultReason!,
          }),
        ),
      ),
    );
  }

  String _q(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(3);
}
