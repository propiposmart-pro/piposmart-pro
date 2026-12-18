part of '../membership_screen.dart';

const Color _kRed = Color(0xFFC91C39);
const Color _kRedSoft = Color(0xFFFDF0F2);
const Color _kLine = Color(0xFFEEF0F3);


class _Shimmer extends StatefulWidget {
  final Widget child;
  const _Shimmer({required this.child});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(
        begin: 0.45,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

class _Bone extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const _Bone({this.width, required this.height, this.radius = 6});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6E9EE),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _PaywallSkeleton extends StatelessWidget {
  const _PaywallSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget tile() => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kLine),
      ),
      child: const Row(
        children: [
          _Bone(width: 42, height: 42, radius: 13),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Bone(width: 90, height: 16),
                SizedBox(height: 8),
                _Bone(width: 140, height: 10),
              ],
            ),
          ),
          _Bone(width: 64, height: 14),
        ],
      ),
    );

    return _Shimmer(
      child: Column(
        children: [
          const _Bone(height: 176, radius: 24),
          const SizedBox(height: 16),
          const _Bone(height: 42, radius: 21),
          const SizedBox(height: 16),
          tile(),
          tile(),
          tile(),
        ],
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String text) => Row(
      children: [
        Icon(icon, size: 16, color: AppPalette.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          item(
            Icons.event_repeat_rounded,
            'Tidak diperpanjang otomatis. Beli paket yang sama untuk menambah masa aktif.',
          ),
          const SizedBox(height: 8),
          item(
            Icons.verified_user_outlined,
            'Pembayaran aman lewat Google Play / App Store. Berlaku per outlet.',
          ),
        ],
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  final List<SubscriptionPurchaseRecord> history;
  final DateFormat dateFmt;
  final String Function(String code) planName;

  const _HistorySection({
    required this.history,
    required this.dateFmt,
    required this.planName,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kLine),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          title: Text(
            'Riwayat pembelian (${history.length})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: AppFont.w700,
              color: AppPalette.ink,
            ),
          ),
          children: history
              .map(
                (h) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt_long_rounded, color: _kRed),
                  title: Text(
                    '${planName(h.planCode)} • ${h.durationMonths} bulan',
                  ),
                  subtitle: Text(
                    '${h.periodStart == null ? '-' : dateFmt.format(h.periodStart!)}'
                    ' – ${h.periodEnd == null ? '-' : dateFmt.format(h.periodEnd!)}',
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _CheckoutBar extends StatelessWidget {
  final String? priceLabel;
  final int months;
  final int bonusMonths;
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final Color accent;

  const _CheckoutBar({
    required this.priceLabel,
    required this.months,
    this.bonusMonths = 0,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.accent = _kRed,
  });

  @override
  Widget build(BuildContext context) {
    final total = months + bonusMonths;
    final enabled = onPressed != null && !busy;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF111827).withValues(alpha: 0.12),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$total bulan${bonusMonths > 0 ? ' · +$bonusMonths bonus' : ''}',
              style: TextStyle(
                fontSize: 10.5,
                color: _kInk.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              priceLabel ?? 'Harga belum tersedia',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: AppFont.w900,
                color: _kInk,
              ),
            ),
            const SizedBox(height: 10),
            Material(
              color: enabled ? accent : const Color(0xFF374151),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: enabled ? onPressed : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: busy
                      ? const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _kInk,
                            ),
                          ),
                        )
                      : Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w800,
                            color: enabled ? (accent.computeLuminance() > 0.5 ? _kInk : Colors.white)
                                : Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String text;
  const _InfoBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kRedSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: AppPalette.ink),
      ),
    );
  }
}
