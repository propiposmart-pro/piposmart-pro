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
      if (duitku) 'QRIS, VA, e-wallet',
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

  /// Diisi bila owner punya lebih dari satu outlet: nama outlet tampil di
  /// atas judul dan seluruh kartu bisa diketuk untuk ganti outlet.
  final String? outletName;
  final bool switching;
  final VoidCallback? onSwitch;

  const _StatusCard({
    required this.access,
    required this.dateFmt,
    this.outletName,
    this.switching = false,
    this.onSwitch,
  });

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
    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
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
                if (outletName != null) ...[
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          outletName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: AppFont.w700,
                            color: AppPalette.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      switching
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.6,
                                color: AppPalette.primary,
                              ),
                            )
                          : const Icon(
                              Icons.expand_more_rounded,
                              size: 16,
                              color: AppPalette.primary,
                            ),
                    ],
                  ),
                  const SizedBox(height: 1),
                ],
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
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onSwitch,
        child: card,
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

/// Halaman riwayat pembelian membership, dibuka dari ikon di app bar.
class _MembershipHistoryScreen extends StatelessWidget {
  final List<SubscriptionPurchaseRecord> history;
  final DateFormat dateFmt;
  final String Function(String code) planName;

  const _MembershipHistoryScreen({
    required this.history,
    required this.dateFmt,
    required this.planName,
  });

  static String _channel(String store) {
    final s = store.toUpperCase();
    if (s.startsWith('APP_STORE')) return 'App Store';
    if (s.startsWith('PLAY')) return 'Google Play';
    if (s.startsWith('TEST')) return 'Uji coba';
    return switch (s) {
      'WALLET' => 'Saldo',
      'DUITKU' => 'QRIS / VA / e-wallet',
      'MANUAL' => 'Transfer bank',
      'ADMIN' => 'Dari admin',
      'TRIAL' => 'Trial',
      _ => store,
    };
  }

  @override
  Widget build(BuildContext context) {
    String fmt(DateTime? d) => d == null ? '-' : dateFmt.format(d);
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Riwayat Membership'),
        backgroundColor: const Color(0xFFF6F7F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: history.isEmpty
          ? const Center(
              child: Text(
                'Belum ada pembelian.',
                style: TextStyle(color: _kMuted),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: history.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final h = history[i];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _kLine),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _kRed.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.workspace_premium_rounded,
                          color: _kRed,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${planName(h.planCode)} · ${h.durationMonths} bulan',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: AppFont.w800,
                                color: _kInk,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${fmt(h.periodStart)} – ${fmt(h.periodEnd)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: _kMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _channel(h.store),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w700,
                            color: _kInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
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
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Blok harga dan tombol sama tinggi, lebar dibagi 11:9.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 11,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$planName · $duration',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: AppFont.w700,
                              color: _kMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              pricePrefix != null && compareLabel == null
                                  ? '${pricePrefix!} ${priceLabel ?? '-'}'
                                  : priceLabel ?? '-',
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: AppFont.w900,
                                color: _kInk,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (compareLabel != null || savingPercent > 0)
                            Row(
                              children: [
                                if (compareLabel != null)
                                  Flexible(
                                    child: Text(
                                      compareLabel!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _kMuted,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ),
                                if (savingPercent > 0) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    'Hemat $savingPercent%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: AppFont.w800,
                                      color: AppPalette.success,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 9,
                      child: GestureDetector(
                        onTap: enabled ? onPressed : null,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: enabled || busy ? 1 : 0.45,
                          child: Container(
                            alignment: Alignment.center,
                            constraints: const BoxConstraints(minHeight: 56),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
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
                                      Flexible(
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

/// Outlet yang sedang diatur membership-nya, dengan tombol ganti outlet.
class _OutletBar extends StatelessWidget {
  final String name;
  final bool busy;
  final VoidCallback? onTap;

  const _OutletBar({required this.name, required this.busy, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kLine),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.storefront_rounded,
                size: 20,
                color: AppPalette.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Outlet',
                      style: TextStyle(fontSize: 11.5, color: _kMuted),
                    ),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: _kInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppPalette.primary,
                        ),
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Ganti',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: AppFont.w800,
                              color: AppPalette.primary,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 16,
                            color: AppPalette.primary,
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

/// Daftar outlet milik owner; mengembalikan id outlet yang dipilih.
class _OutletPickerSheet extends StatelessWidget {
  final List<Outlet> outlets;
  final String? currentId;

  const _OutletPickerSheet({required this.outlets, required this.currentId});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E5EA),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Text(
                'Pilih outlet',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                  color: _kInk,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Paket dan masa aktif diatur per outlet.',
                style: TextStyle(fontSize: 12.5, color: _kMuted),
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                itemCount: outlets.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final o = outlets[i];
                  final current = o.id == currentId;
                  final initial = o.nama.trim().isEmpty
                      ? '?'
                      : o.nama.trim()[0].toUpperCase();
                  return Material(
                    color: current
                        ? AppPalette.primary.withValues(alpha: 0.05)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.pop(context, o.id),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: current ? AppPalette.primary : _kLine,
                            width: current ? 1.4 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: current
                                    ? AppPalette.primary
                                    : const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Text(
                                initial,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: AppFont.w800,
                                  color: current ? Colors.white : _kInk,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    o.nama,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      height: 1.25,
                                      fontWeight: AppFont.w700,
                                      color: _kInk,
                                    ),
                                  ),
                                  if (current)
                                    const Text(
                                      'Sedang dipakai',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppPalette.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Icon(
                              current
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 20,
                              color: current ? AppPalette.primary : _kLine,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
