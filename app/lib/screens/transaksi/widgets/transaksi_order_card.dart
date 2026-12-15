part of '../transaksi_screen.dart';

class _OrderCard extends StatelessWidget {
  final _Order order;
  final bool selecting;
  final bool selected;
  final bool canChange;
  final VoidCallback onTap;
  final VoidCallback onChange;
  final VoidCallback onDetail;

  const _OrderCard({
    required this.order,
    required this.selecting,
    required this.selected,
    required this.canChange,
    required this.onTap,
    required this.onChange,
    required this.onDetail,
  });

  static final _fmt = DateFormat('dd MMM, HH:mm', 'id_ID');

  Widget _timeCell(IconData icon, String label, DateTime? v) => Expanded(
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppPalette.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: AppPalette.muted),
              ),
              Text(
                v == null ? '-' : _fmt.format(v),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = _styles[order.status];
    final pay = order.payLabel;
    final (payColor, payBg) = switch (pay) {
      'Lunas' => (AppPalette.success, const Color(0xFFE3F7EC)),
      'DP' => (const Color(0xFFE07A00), const Color(0xFFFFEEDB)),
      _ => (AppPalette.danger, const Color(0xFFFDE8E8)),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: selected ? AppPalette.primary : const Color(0xFFEEF0F4),
          width: selected ? 1.6 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Baris 1: ID + badge status.
                          Row(
                            children: [
                              if (selecting) ...[
                                Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 20,
                                  color: selected
                                      ? AppPalette.primary
                                      : canChange
                                      ? AppPalette.muted
                                      : const Color(0xFFDDE2E8),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    order.id,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: AppFont.w800,
                                      letterSpacing: 0.3,
                                      color: AppPalette.ink,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (s != null) ...[
                                _Badge(
                                  s.label.toUpperCase(),
                                  s.color,
                                  s.bg,
                                  icon: s.icon,
                                  iconAsset: _statusBadgeAsset(s.label),
                                ),
                                const SizedBox(width: 6),
                              ],
                              _Badge(pay, payColor, payBg),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Baris 2: avatar dan nama pelanggan.
                          Row(
                            children: [
                              ClipOval(
                                child: Image.asset(
                                  customerAvatarAsset(order.gender),
                                  width: 46,
                                  height: 46,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  order.nama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: AppFont.w800,
                                    color: AppPalette.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Baris 3: ringkasan layanan dan total, dua kolom.
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(
                                color: const Color(0xFFD5DBE5),
                                width: 1.2,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Layanan',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppPalette.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${order.layanan} layanan',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: AppFont.w700,
                                          color: AppPalette.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 30,
                                  color: const Color(0xFFE3E7EE),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'Total',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppPalette.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          CurrencyFormatter.formatToRupiah(
                                            order.total,
                                          ),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: AppFont.w800,
                                            color: AppPalette.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Baris 4: waktu.
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(
                                color: const Color(0xFFD5DBE5),
                                width: 1.2,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                _timeCell(
                                  Icons.inbox_rounded,
                                  'Diterima',
                                  order.masuk,
                                ),
                                Container(
                                  width: 1,
                                  height: 28,
                                  color: const Color(0xFFE3E6EC),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                _timeCell(
                                  Icons.event_available_rounded,
                                  'Estimasi Selesai',
                                  order.estimasi,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Baris 4: aksi.
                          Row(
                            children: [
                              if (canChange && !selecting)
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: OutlinedButton(
                                      onPressed: onChange,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppPalette.ink,
                                        side: const BorderSide(
                                          color: Color(0xFFD5DAE2),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: AppFont.w700,
                                        ),
                                      ),
                                      child: const Text('Ganti status'),
                                    ),
                                  ),
                                ),
                              if (canChange && !selecting)
                                const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: OutlinedButton(
                                    onPressed: onDetail,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppPalette.primary,
                                      side: const BorderSide(
                                        color: AppPalette.primary,
                                        width: 1.2,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: AppFont.w700,
                                      ),
                                    ),
                                    child: const Text('Lihat detail'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bone(double w, double h) =>
        AppSkeletonBox(width: w, height: h, radius: 6);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [bone(110, 12), const Spacer(), bone(70, 16)]),
          const SizedBox(height: 14),
          Row(
            children: [
              bone(36, 36),
              const SizedBox(width: 10),
              bone(100, 12),
              const Spacer(),
              bone(80, 14),
            ],
          ),
          const SizedBox(height: 14),
          bone(double.infinity, 10),
          const SizedBox(height: 8),
          bone(double.infinity, 10),
        ],
      ),
    );
  }
}
