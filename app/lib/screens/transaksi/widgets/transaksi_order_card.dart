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

  static final _fmt = DateFormat('EEEE, dd-MM-yy HH:mm', 'id_ID');

  @override
  Widget build(BuildContext context) {
    final s = _styles[order.status];
    final pay = order.payLabel;
    final (payColor, payBg) = switch (pay) {
      'Lunas' => (AppPalette.success, const Color(0xFFE3F7EC)),
      'DP' => (const Color(0xFFE07A00), const Color(0xFFFFEEDB)),
      _ => (AppPalette.danger, const Color(0xFFFDE8E8)),
    };
    final female = order.gender.toUpperCase().startsWith('P');

    Widget row(String label, DateTime? v) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 0.3,
                color: AppPalette.muted,
              ),
            ),
          ),
          Text(
            v == null ? '-' : _fmt.format(v),
            style: const TextStyle(fontSize: 11, color: AppPalette.ink),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppPalette.primary : const Color(0xFFEDEFF3),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                      child: Text(
                        order.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    if (s != null)
                      _Badge(
                        s.label.toUpperCase(),
                        s.color,
                        s.bg,
                        icon: s.icon,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: female
                          ? const Color(0xFFFDE8EE)
                          : const Color(0xFFE6F0FD),
                      child: Icon(
                        female ? Icons.face_3_rounded : Icons.face_rounded,
                        size: 22,
                        color: female
                            ? const Color(0xFFD6336C)
                            : const Color(0xFF1E6FD9),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                          Text(
                            '${order.layanan} Layanan',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _Badge(pay, payColor, payBg),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyFormatter.formatToRupiah(order.total),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                            color: AppPalette.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                row('WAKTU DITERIMA', order.masuk),
                row('ESTIMASI DIAMBIL', order.estimasi),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (canChange && !selecting)
                      InkWell(
                        onTap: onChange,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'GANTI STATUS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    InkWell(
                      onTap: onDetail,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 7,
                        ),
                        child: Text(
                          'LIHAT DETAIL →',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w700,
                            color: AppPalette.primary,
                          ),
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
