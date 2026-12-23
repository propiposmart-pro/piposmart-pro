import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_font.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/subscription_provider.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'payment_order_screen.dart';

const Color _ink = Color(0xFF17181C);
const Color _muted = Color(0xFF6B6F76);
const Color _line = Color(0xFFEEF0F3);

/// Saldo owner: top up sekali, lalu dipakai untuk aktivasi membership di
/// semua outlet milik owner. Saldo tidak bisa ditarik.
class WalletScreen extends StatefulWidget {
  final String outletId;

  const WalletScreen({super.key, required this.outletId});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

enum _TopupMethod { store, duitku, manual }

class _WalletScreenState extends State<WalletScreen> {
  final _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  String? _packageId;
  _TopupMethod? _method;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    final sub = context.read<SubscriptionProvider>();
    await Future.wait([
      sub.loadWallet(widget.outletId),
      sub.loadOrders(widget.outletId),
    ]);
  }

  List<_TopupMethod> _methods(SubscriptionProvider sub) => [
    if (sub.topupViaStore) _TopupMethod.store,
    if (sub.duitkuAvailable) _TopupMethod.duitku,
    if (sub.manualAvailable) _TopupMethod.manual,
  ];

  Future<void> _topup(SubscriptionProvider sub, TopupPackage pkg) async {
    final method = _method ?? _methods(sub).first;
    if (method == _TopupMethod.store) {
      final (outcome, message) = await sub.buyTopupFromStore(
        outletId: widget.outletId,
        package: pkg,
      );
      if (!mounted || outcome == PurchaseOutcome.cancelled) return;
      CustomToast.show(
        context,
        message: message,
        isError: outcome != PurchaseOutcome.success,
      );
      return;
    }
    final (order, message) = await sub.createOrder(
      outletId: widget.outletId,
      productId: pkg.id,
      method: method == _TopupMethod.duitku ? 'DUITKU' : 'MANUAL',
      kind: 'TOPUP',
    );
    if (!mounted) return;
    if (order == null) {
      CustomToast.show(context, message: message, isError: true);
      return;
    }
    await _openOrder(order, launchDuitku: method == _TopupMethod.duitku);
  }

  Future<void> _openOrder(
    PaymentOrder order, {
    bool launchDuitku = false,
  }) async {
    if (launchDuitku && order.redirectUrl.isNotEmpty) {
      await launchUrl(
        Uri.parse(order.redirectUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PaymentOrderScreen(order: order, planName: 'Top up saldo'),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openTopupSheet(SubscriptionProvider sub) async {
    final methods = _methods(sub);
    if (!sub.topupAvailable || methods.isEmpty || sub.wallet.packages.isEmpty) {
      CustomToast.show(
        context,
        message: 'Top up belum tersedia di perangkat ini.',
        isError: true,
      );
      return;
    }
    final pick = await showModalBottomSheet<(TopupPackage, _TopupMethod)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TopupSheet(
        packages: sub.wallet.packages,
        methods: methods,
        initialPackageId: _packageId,
        initialMethod: _method,
        rupiah: _rupiah,
      ),
    );
    if (pick == null || !mounted) return;
    _packageId = pick.$1.id;
    _method = pick.$2;
    await _topup(sub, pick.$1);
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final wallet = sub.wallet;
    final dayFmt = DateFormat('EEEE, d MMM yyyy', 'id_ID');
    final timeFmt = DateFormat('HH:mm', 'id_ID');

    // Riwayat dikelompokkan per tanggal.
    final groups = <String, List<WalletEntry>>{};
    for (final e in wallet.entries) {
      final key = e.createdAt == null ? 'Lainnya' : dayFmt.format(e.createdAt!);
      groups.putIfAbsent(key, () => []).add(e);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: const Text('Saldo'),
        backgroundColor: const Color(0xFFF7F8FA),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _BalanceCard(
              balance: _rupiah.format(wallet.balance),
              busy: sub.isPurchasing,
              onTopup: sub.topupAvailable ? () => _openTopupSheet(sub) : null,
              onUse: () => Navigator.maybePop(context),
            ),
            if (!sub.topupAvailable) ...[
              const SizedBox(height: 12),
              const _Note(
                text:
                    'Top up belum tersedia di perangkat ini. Saldo yang '
                    'sudah ada tetap bisa dipakai untuk aktivasi membership.',
              ),
            ],
            if (sub.openTopupOrders.isNotEmpty) ...[
              const SizedBox(height: 20),
              const _Title('Menunggu pembayaran'),
              const SizedBox(height: 10),
              for (final o in sub.openTopupOrders) ...[
                _OpenTopup(
                  order: o,
                  title: 'Top up ${_rupiah.format(o.baseAmount)}',
                  amount: _rupiah.format(o.amount),
                  onTap: () => _openOrder(o),
                ),
                const SizedBox(height: 8),
              ],
            ],
            const SizedBox(height: 20),
            const _Title('Riwayat saldo'),
            const SizedBox(height: 10),
            if (wallet.entries.isEmpty)
              const _Note(text: 'Belum ada mutasi saldo.')
            else
              for (final g in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 6, top: 4),
                  child: Text(
                    g.key,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                      color: _muted,
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _line),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < g.value.length; i++) ...[
                        if (i > 0) const Divider(height: 1, color: _line),
                        _EntryRow(
                          entry: g.value[i],
                          amount:
                              '${g.value[i].amount > 0 ? '+' : '−'}'
                              '${_rupiah.format(g.value[i].amount.abs())}',
                          date: g.value[i].createdAt == null
                              ? ''
                              : timeFmt.format(g.value[i].createdAt!),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final String balance;
  final bool busy;
  final VoidCallback? onTopup;
  final VoidCallback onUse;

  const _BalanceCard({
    required this.balance,
    required this.busy,
    required this.onTopup,
    required this.onUse,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppPalette.primary, AppPalette.primaryDeep],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                size: 18,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Text(
                'Saldo kamu',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w600,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              balance,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: AppFont.w900,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Untuk membership di semua outletmu · tidak bisa ditarik',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _CardButton(
                  icon: Icons.add_rounded,
                  label: 'Top up',
                  filled: true,
                  busy: busy,
                  onTap: onTopup,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CardButton(
                  icon: Icons.workspace_premium_rounded,
                  label: 'Membership',
                  filled: false,
                  onTap: onUse,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final bool busy;
  final VoidCallback? onTap;

  const _CardButton({
    required this.icon,
    required this.label,
    required this.filled,
    this.busy = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppPalette.primary : Colors.white;
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: filled ? Colors.white : Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: busy ? null : onTap,
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                else
                  Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                    color: fg,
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

/// Lembar top up: pilih nominal dan metode bayar. Mengembalikan pilihan.
class _TopupSheet extends StatefulWidget {
  final List<TopupPackage> packages;
  final List<_TopupMethod> methods;
  final String? initialPackageId;
  final _TopupMethod? initialMethod;
  final NumberFormat rupiah;

  const _TopupSheet({
    required this.packages,
    required this.methods,
    required this.initialPackageId,
    required this.initialMethod,
    required this.rupiah,
  });

  @override
  State<_TopupSheet> createState() => _TopupSheetState();
}

class _TopupSheetState extends State<_TopupSheet> {
  late String _packageId =
      widget.packages.any((p) => p.id == widget.initialPackageId)
      ? widget.initialPackageId!
      : widget.packages[widget.packages.length > 1 ? 1 : 0].id;
  late _TopupMethod _method = widget.methods.contains(widget.initialMethod)
      ? widget.initialMethod!
      : widget.methods.first;

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final pkg = widget.packages.firstWhere((p) => p.id == _packageId);
    String priceOf(TopupPackage p) {
      if (_method == _TopupMethod.store) {
        return sub.topupStoreProduct(p)?.priceString ??
            widget.rupiah.format(p.amount);
      }
      return widget.rupiah.format(p.amount);
    }

    final storeMissing =
        _method == _TopupMethod.store && sub.topupStoreProduct(pkg) == null;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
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
              const SizedBox(height: 16),
              const Text(
                'Top up saldo',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 14),
              const _Title('Pilih nominal'),
              const SizedBox(height: 8),
              for (final p in widget.packages) ...[
                _PackageTile(
                  amount: widget.rupiah.format(p.amount),
                  bonus: p.bonus > 0 ? widget.rupiah.format(p.bonus) : null,
                  selected: p.id == _packageId,
                  onTap: () => setState(() => _packageId = p.id),
                ),
                const SizedBox(height: 8),
              ],
              if (widget.methods.isNotEmpty) ...[
                const SizedBox(height: 8),
                const _Title('Bayar dengan'),
                const SizedBox(height: 8),
                for (final m in widget.methods) ...[
                  _MethodTile(
                    icon: switch (m) {
                      _TopupMethod.store => Icons.shop_rounded,
                      _TopupMethod.duitku => Icons.qr_code_2_rounded,
                      _TopupMethod.manual => Icons.account_balance_rounded,
                    },
                    title: switch (m) {
                      _TopupMethod.store => 'App Store',
                      _TopupMethod.duitku => 'QRIS, Virtual Account, e-wallet',
                      _TopupMethod.manual => 'Transfer bank manual',
                    },
                    detail: switch (m) {
                      _TopupMethod.store => 'Lewat akun Apple · saldo masuk seketika',
                      _TopupMethod.duitku =>
                        'Lewat Duitku · saldo masuk otomatis',
                      _TopupMethod.manual =>
                        'Ada kode unik · masuk setelah diverifikasi',
                    },
                    selected: m == _method,
                    onTap: () => setState(() => _method = m),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  const Text(
                    'Saldo masuk',
                    style: TextStyle(fontSize: 13, color: _muted),
                  ),
                  const Spacer(),
                  Text(
                    widget.rupiah.format(pkg.credit),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w900,
                      color: _ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: storeMissing
                      ? null
                      : () => Navigator.pop(context, (pkg, _method)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _method == _TopupMethod.manual
                              ? 'Buat order transfer'
                              : 'Bayar sekarang',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                      ),
                      Text(
                        priceOf(pkg),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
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

class _PackageTile extends StatelessWidget {
  final String amount;
  final String? bonus;
  final bool selected;
  final VoidCallback onTap;

  const _PackageTile({
    required this.amount,
    required this.bonus,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppPalette.primary.withValues(alpha: 0.05)
          : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.primary : _line,
              width: selected ? 1.6 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      amount,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: AppFont.w800,
                        color: _ink,
                      ),
                    ),
                    if (bonus != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '+$bonus bonus',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            color: AppPalette.success,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _Radio(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  const _Radio({required this.selected});

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: selected ? AppPalette.primary : const Color(0xFFC9CDD3),
        width: selected ? 6 : 1.6,
      ),
    ),
  );
}

class _MethodTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  const _MethodTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppPalette.primary.withValues(alpha: 0.05)
          : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.primary : _line,
              width: selected ? 1.8 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: _ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _Radio(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenTopup extends StatelessWidget {
  final PaymentOrder order;
  final String title;
  final String amount;
  final VoidCallback onTap;

  const _OpenTopup({
    required this.order,
    required this.title,
    required this.amount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFF8E6),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.schedule_rounded, color: AppPalette.warning),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${order.statusLabel} · $amount',
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  final WalletEntry entry;
  final String amount;
  final String date;

  const _EntryRow({
    required this.entry,
    required this.amount,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    final plus = entry.amount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: plus ? const Color(0xFFE8F8F0) : AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              plus ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 18,
              color: plus ? AppPalette.success : AppPalette.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.note.isNotEmpty ? entry.note : entry.typeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: AppFont.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    entry.typeLabel,
                    if (entry.outletId.isNotEmpty) 'Outlet ${entry.outletId}',
                    if (date.isNotEmpty) date,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 11.5, color: _muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: AppFont.w800,
              color: plus ? AppPalette.success : _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 15, fontWeight: AppFont.w800, color: _ink),
  );
}

class _Note extends StatelessWidget {
  final String text;

  const _Note({required this.text});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _line),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12.5, height: 1.35, color: _muted),
    ),
  );
}
