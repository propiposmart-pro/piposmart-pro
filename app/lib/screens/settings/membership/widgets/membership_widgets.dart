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
  final String? storeName;
  final bool duitku;
  final bool manual;

  const _TrustRow({this.storeName, this.duitku = false, this.manual = false});

  @override
  Widget build(BuildContext context) {
    final channels = [
      ?storeName,
      if (duitku) 'Duitku (QRIS, VA, e-wallet)',
      if (manual) 'transfer bank',
    ];
    Widget item(IconData icon, String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppPalette.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              color: AppPalette.muted,
            ),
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
            channels.isEmpty
                ? 'Berlaku untuk outlet ini.'
                : 'Bayar lewat ${channels.join(', ')}. Berlaku untuk outlet ini.',
          ),
        ],
      ),
    );
  }
}

/// Status membership outlet saat ini: trial, aktif, atau habis.
class _StatusCard extends StatelessWidget {
  final OutletAccess access;
  final DateFormat dateFmt;

  const _StatusCard({required this.access, required this.dateFmt});

  @override
  Widget build(BuildContext context) {
    final exp = access.expiresAt;
    final (
      Color color,
      IconData icon,
      String title,
      String detail,
    ) = switch (access.status) {
      'ACTIVE' => (
        access.daysLeft <= 7 ? AppPalette.warning : AppPalette.success,
        Icons.verified_rounded,
        'Paket ${access.planNama} aktif',
        exp == null
            ? 'Masa aktif berjalan'
            : 'Sampai ${dateFmt.format(exp)} · sisa ${access.daysLeft} hari',
      ),
      'TRIAL' => (
        AppPalette.info,
        Icons.hourglass_bottom_rounded,
        'Masa coba gratis',
        exp == null
            ? 'Coba semua fitur sebelum berlangganan'
            : 'Berakhir ${dateFmt.format(exp)} · sisa ${access.daysLeft} hari',
      ),
      _ => (
        AppPalette.danger,
        Icons.error_outline_rounded,
        'Membership Anda sudah berakhir',
        access.canTransact
            ? 'Kapan pun siap, pilih paket di bawah untuk melanjutkan.'
            : 'Transaksi sementara dibatasi sampai membership diperpanjang.',
      ),
    };
    final soon = access.isActive && access.daysLeft <= 7;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                    color: _kInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  soon ? '$detail · segera perpanjang' : detail,
                  style: const TextStyle(fontSize: 12.5, color: _kMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Order Duitku / transfer yang belum selesai, dengan ajakan untuk melanjutkan.
class _OpenOrderCard extends StatelessWidget {
  final PaymentOrder order;
  final String planName;
  final String amountLabel;
  final VoidCallback onTap;

  const _OpenOrderCard({
    required this.order,
    required this.planName,
    required this.amountLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon, String action) = order.isRejected
        ? (AppPalette.danger, Icons.error_rounded, 'Unggah ulang bukti')
        : order.isWaitingReview
        ? (AppPalette.info, Icons.manage_search_rounded, 'Lihat status')
        : order.isManual
        ? (
            AppPalette.warning,
            Icons.account_balance_rounded,
            'Lanjutkan transfer',
          )
        : (AppPalette.warning, Icons.qr_code_2_rounded, 'Lanjutkan pembayaran');
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.statusLabel,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$planName ${order.durationMonths} bulan · $amountLabel · ${order.methodLabel}',
                      style: const TextStyle(fontSize: 12.5, color: _kInk),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                action,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w800,
                  color: color,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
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
  final String? pricePrefix;
  final String? compareLabel;
  final String? perMonthLabel;
  final int savingPercent;
  final String planName;
  final int months;
  final int bonusMonths;
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final Color accent;

  const _CheckoutBar({
    required this.priceLabel,
    required this.months,
    required this.planName,
    this.pricePrefix,
    this.compareLabel,
    this.perMonthLabel,
    this.savingPercent = 0,
    this.bonusMonths = 0,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.accent = _kRed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final duration = bonusMonths > 0
        ? '$months + $bonusMonths bulan'
        : '$months bulan';
    final deep = Color.lerp(accent, Colors.black, 0.2)!;

    Widget chip(String text, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: AppFont.w800, color: fg),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF111827).withValues(alpha: 0.10),
            blurRadius: 28,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: _kLine,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            chip(
                              planName.toUpperCase(),
                              accent.withValues(alpha: 0.12),
                              accent,
                            ),
                            chip(duration, const Color(0xFFF3F4F6), _kInk),
                            if (savingPercent > 0)
                              chip(
                                'Hemat $savingPercent%',
                                AppPalette.success.withValues(alpha: 0.12),
                                AppPalette.success,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            if (pricePrefix != null && compareLabel == null)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Text(
                                  pricePrefix!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _kMuted,
                                  ),
                                ),
                              ),
                            Flexible(
                              child: Text(
                                priceLabel ?? '-',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: AppFont.w900,
                                  color: _kInk,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            if (compareLabel != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                compareLabel!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _kMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (perMonthLabel != null)
                          Text(
                            '≈ $perMonthLabel / bulan',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _kInk.withValues(alpha: 0.55),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: enabled ? onPressed : null,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: enabled || busy ? 1 : 0.45,
                      child: Container(
                        height: 52,
                        constraints: const BoxConstraints(minWidth: 132),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: deep,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: enabled
                              ? [
                                  BoxShadow(
                                    color: deep.withValues(alpha: 0.3),
                                    blurRadius: 12,
                                    offset: const Offset(0, 5),
                                  ),
                                ]
                              : null,
                        ),
                        child: busy
                            ? const Center(
                                widthFactor: 1,
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 140,
                                    ),
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: AppFont.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ],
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

/// Ringkas saldo owner di halaman membership; ketuk untuk top up & riwayat.
class _WalletCard extends StatelessWidget {
  final String balance;
  final VoidCallback onTap;

  const _WalletCard({required this.balance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppPalette.primaryBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppPalette.brandGradient,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Saldo',
                      style: TextStyle(fontSize: 12, color: _kMuted),
                    ),
                    Text(
                      balance,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w900,
                        color: _kInk,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: AppPalette.primary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Top up',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: AppFont.w800,
                        color: AppPalette.primary,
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
  }
}
