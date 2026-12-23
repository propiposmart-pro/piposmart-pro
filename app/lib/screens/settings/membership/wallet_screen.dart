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
  final _dateFmt = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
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

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final wallet = sub.wallet;
    final packages = wallet.packages;
    final methods = _methods(sub);
    final method = methods.contains(_method)
        ? _method!
        : (methods.isEmpty ? null : methods.first);
    TopupPackage? selected;
    for (final p in packages) {
      if (p.id == _packageId) selected = p;
    }
    selected ??= packages.isEmpty
        ? null
        : packages[packages.length > 1 ? 1 : 0];
    final storePrice = selected == null || method != _TopupMethod.store
        ? null
        : sub.topupStoreProduct(selected);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: const Text('Saldo'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      bottomNavigationBar: selected == null || method == null
          ? null
          : _TopupBar(
              label: storePrice != null
                  ? 'Top up ${storePrice.priceString}'
                  : 'Top up ${_rupiah.format(selected.amount)}',
              credit: _rupiah.format(selected.credit),
              busy: sub.isPurchasing,
              onPressed: method == _TopupMethod.store && storePrice == null
                  ? null
                  : () => _topup(sub, selected!),
            ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _BalanceCard(balance: _rupiah.format(wallet.balance)),
            const SizedBox(height: 16),
            for (final o in sub.openTopupOrders) ...[
              _OpenTopup(
                order: o,
                title: 'Top up ${_rupiah.format(o.baseAmount)}',
                amount: _rupiah.format(o.amount),
                onTap: () => _openOrder(o),
              ),
              const SizedBox(height: 10),
            ],
            if (!sub.topupAvailable)
              const _Note(
                text:
                    'Top up belum tersedia di perangkat ini. Saldo yang '
                    'sudah ada tetap bisa dipakai untuk aktivasi membership.',
              )
            else ...[
              const _Title('Pilih nominal'),
              const SizedBox(height: 10),
              if (packages.isEmpty)
                const _Note(text: 'Paket top up belum tersedia.')
              else
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.9,
                  children: [
                    for (final p in packages)
                      _PackageTile(
                        amount: _rupiah.format(p.amount),
                        bonus: p.bonus > 0
                            ? '+${_rupiah.format(p.bonus)}'
                            : null,
                        selected: p.id == selected?.id,
                        onTap: () => setState(() => _packageId = p.id),
                      ),
                  ],
                ),
              if (methods.length > 1) ...[
                const SizedBox(height: 18),
                const _Title('Bayar dengan'),
                const SizedBox(height: 10),
                for (final m in methods) ...[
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
                      _TopupMethod.store => 'Saldo masuk seketika.',
                      _TopupMethod.duitku =>
                        'Lewat Duitku. Saldo masuk otomatis setelah bayar.',
                      _TopupMethod.manual =>
                        'Saldo masuk setelah bukti diverifikasi admin.',
                    },
                    selected: m == method,
                    onTap: () => setState(() => _method = m),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
            const SizedBox(height: 18),
            const _Title('Riwayat saldo'),
            const SizedBox(height: 10),
            if (wallet.entries.isEmpty)
              const _Note(text: 'Belum ada mutasi saldo.')
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < wallet.entries.length; i++) ...[
                      if (i > 0) const Divider(height: 1, color: _line),
                      _EntryRow(
                        entry: wallet.entries[i],
                        amount:
                            '${wallet.entries[i].amount > 0 ? '+' : '−'}'
                            '${_rupiah.format(wallet.entries[i].amount.abs())}',
                        date: wallet.entries[i].createdAt == null
                            ? ''
                            : _dateFmt.format(wallet.entries[i].createdAt!),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final String balance;

  const _BalanceCard({required this.balance});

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
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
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
          const SizedBox(height: 12),
          Text(
            balance,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: AppFont.w900,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Bisa dipakai untuk aktivasi membership di semua outlet milikmu. '
            'Saldo tidak bisa ditarik.',
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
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
      color: selected ? AppPalette.primaryPale : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.primary : _line,
              width: selected ? 1.8 : 1.2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                amount,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: AppFont.w900,
                  color: selected ? AppPalette.primary : _ink,
                ),
              ),
              if (bonus != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Bonus $bonus',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: AppFont.w700,
                    color: AppPalette.success,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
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
                      style: const TextStyle(fontSize: 11.5, color: _muted),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppPalette.primary : _muted,
                size: 20,
              ),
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

class _TopupBar extends StatelessWidget {
  final String label;
  final String credit;
  final bool busy;
  final VoidCallback? onPressed;

  const _TopupBar({
    required this.label,
    required this.credit,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Text(
                    'Saldo masuk',
                    style: TextStyle(fontSize: 13, color: _muted),
                  ),
                  const Spacer(),
                  Text(
                    credit,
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
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: busy ? null : onPressed,
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w800,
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
