part of '../transaksi_screen.dart';

// ─── Sheet Ganti Status ──────────────────────────────────────────────────────

class _ChangeStatusSheet extends StatefulWidget {
  final int count;
  final String current;
  final List<String> allowed;
  final List<String> statuses;
  final bool anyPaid;
  const _ChangeStatusSheet({
    required this.count,
    required this.current,
    required this.allowed,
    required this.statuses,
    required this.anyPaid,
  });

  @override
  State<_ChangeStatusSheet> createState() => _ChangeStatusSheetState();
}

class _ChangeStatusSheetState extends State<_ChangeStatusSheet> {
  String? _picked;
  final _alasan = TextEditingController();

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final batal = _picked == 'Batal';
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDE2E8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ganti Status',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Text(
                  widget.count > 1
                      ? 'Mengubah status untuk ${widget.count} transaksi terpilih'
                      : 'Mengubah status untuk transaksi terpilih',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
                const SizedBox(height: 14),
                for (final st in widget.statuses)
                  _StatusOption(
                    style: _styles[st]!,
                    enabled: widget.allowed.contains(st),
                    picked: _picked == st,
                    onTap: () => setState(() => _picked = st),
                  ),
                if (batal) ...[
                  const SizedBox(height: 4),
                  TextField(
                    controller: _alasan,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Alasan pembatalan (opsional)',
                      hintStyle: const TextStyle(fontSize: 13),
                      filled: true,
                      fillColor: AppPalette.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (widget.anyPaid)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Pesanan ini sudah dibayar. Uangnya akan tercatat sebagai pembatalan (dikembalikan ke pelanggan).',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppPalette.danger,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      disabledBackgroundColor: const Color(0xFFEDEFF3),
                      disabledForegroundColor: AppPalette.ink,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _picked == null
                        ? null
                        : () => Navigator.pop(context, (
                            _picked!,
                            _alasan.text.trim(),
                          )),
                    child: const Text(
                      'Update Status',
                      style: TextStyle(fontWeight: AppFont.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusOption extends StatelessWidget {
  final _StatusStyle style;
  final bool enabled;
  final bool picked;
  final VoidCallback onTap;
  const _StatusOption({
    required this.style,
    required this.enabled,
    required this.picked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: enabled ? AppPalette.surface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: picked ? AppPalette.primary : const Color(0xFFE5E8EC),
                width: picked ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Image.asset(
                      _statusIconAsset(style.label),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        style.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                      Text(
                        style.desc,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  picked
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: picked ? AppPalette.primary : AppPalette.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _statusIconAsset(String label) => switch (label) {
  'Diproses' => AppImages.icProses,
  'Siap Diambil' => AppImages.icSiapAmbil,
  'Selesai' => AppImages.icSelesai,
  'Dibatalkan' => AppImages.icBatal,
  _ => AppImages.icAntrian,
};
