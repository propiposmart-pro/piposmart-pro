import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/subscription_provider.dart';

/// Halaman membership outlet: status, pilihan paket (Basic/Business/Pro),
/// pembelian lewat store (RevenueCat), dan riwayat.
class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  int _months = 1;
  final _dateFmt = DateFormat('d MMM yyyy', 'id_ID');

  String? get _outletId => context.read<AppProvider>().outlet?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() =>
      context.read<SubscriptionProvider>().load(outletId: _outletId);

  Future<void> _buy(SubscriptionPlan plan, PlanProduct product) async {
    final outletId = _outletId;
    if (outletId == null) return;
    final sub = context.read<SubscriptionProvider>();
    final current = sub.access;

    if (current != null && current.isActive && current.planCode != plan.code) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ganti paket?'),
          content: Text(
            'Paket ${current.planNama} masih aktif sampai '
            '${current.expiresAt == null ? '-' : _dateFmt.format(current.expiresAt!)}. '
            'Jika beralih ke ${plan.nama}, masa aktif baru dihitung mulai hari ini '
            'dan sisa masa paket lama tidak dipindahkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tetap ganti'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    final (outcome, message) = await sub.buy(
      outletId: outletId,
      productId: product.productId,
    );
    if (!mounted || outcome == PurchaseOutcome.cancelled) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: outcome == PurchaseOutcome.success
            ? AppPalette.success
            : AppPalette.danger,
      ),
    );
  }

  Future<void> _restore() async {
    final outletId = _outletId;
    if (outletId == null) return;
    final n = await context.read<SubscriptionProvider>().restoreUnclaimed(
      outletId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          n > 0
              ? '$n pembelian berhasil dipulihkan'
              : 'Tidak ada pembelian yang perlu dipulihkan',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final outlet = context.watch<AppProvider>().outlet;
    final isOwner = context.watch<AuthProvider>().actorType == 'user';

    return Scaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        title: const Text('Membership Outlet'),
        actions: [
          if (isOwner && sub.storeAvailable)
            IconButton(
              tooltip: 'Pulihkan pembelian',
              icon: const Icon(Icons.restore_rounded),
              onPressed: sub.isPurchasing ? null : _restore,
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _StatusCard(
              outletName: outlet?.nama ?? '-',
              access: sub.access,
              dateFmt: _dateFmt,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pilih paket',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('1 bulan')),
                    ButtonSegment(value: 12, label: Text('12 bulan')),
                  ],
                  selected: {_months},
                  onSelectionChanged: (s) => setState(() => _months = s.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (sub.isLoading && sub.plans.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (sub.plans.isEmpty)
              _InfoBox(text: sub.error ?? 'Paket belum tersedia.')
            else
              ...sub.plans.map((plan) {
                final product = plan.products
                    .where((p) => p.durationMonths == _months)
                    .firstOrNull;
                final storeProduct = product == null
                    ? null
                    : sub.storeProduct(product.productId);
                return _PlanCard(
                  plan: plan,
                  isCurrent:
                      sub.access?.isActive == true &&
                      sub.access?.planCode == plan.code,
                  priceLabel: storeProduct?.priceString,
                  months: _months,
                  buyLabel: !isOwner
                      ? 'Hanya owner yang dapat membeli'
                      : !sub.storeAvailable
                      ? 'Pembayaran store belum aktif'
                      : storeProduct == null
                      ? 'Belum tersedia di store'
                      : (sub.access?.isActive == true &&
                            sub.access?.planCode == plan.code)
                      ? 'Perpanjang'
                      : 'Pilih ${plan.nama}',
                  onBuy:
                      isOwner &&
                          storeProduct != null &&
                          product != null &&
                          !sub.isPurchasing
                      ? () => _buy(plan, product)
                      : null,
                );
              }),
            if (sub.isPurchasing)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            const SizedBox(height: 8),
            const _InfoBox(
              text:
                  'Langganan berlaku per outlet dan tidak diperpanjang otomatis. '
                  'Pembelian paket yang sama menambah masa aktif dari tanggal berakhir.',
            ),
            if (sub.history.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'Riwayat',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 8),
              ...sub.history.map(
                (h) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppPalette.primary,
                  ),
                  title: Text(
                    '${_planName(sub, h.planCode)} • ${h.durationMonths} bulan',
                  ),
                  subtitle: Text(
                    '${h.periodStart == null ? '-' : _dateFmt.format(h.periodStart!)}'
                    ' – ${h.periodEnd == null ? '-' : _dateFmt.format(h.periodEnd!)}',
                  ),
                  trailing: Text(
                    h.store.replaceAll('_', ' '),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _planName(SubscriptionProvider sub, String code) =>
      sub.plans.where((p) => p.code == code).firstOrNull?.nama ?? code;
}

class _StatusCard extends StatelessWidget {
  final String outletName;
  final OutletAccess? access;
  final DateFormat dateFmt;

  const _StatusCard({
    required this.outletName,
    required this.access,
    required this.dateFmt,
  });

  @override
  Widget build(BuildContext context) {
    final a = access;
    final (label, color) = switch (a?.status) {
      'TRIAL' => ('Masa trial', AppPalette.info),
      'ACTIVE' => ('Aktif', AppPalette.success),
      'EXPIRED' => ('Masa aktif habis', AppPalette.danger),
      _ => ('Memuat…', AppPalette.muted),
    };
    final until = a?.expiresAt == null ? '-' : dateFmt.format(a!.expiresAt!);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            outletName,
            style: const TextStyle(fontSize: 13, color: AppPalette.muted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  a == null
                      ? '-'
                      : a.isTrial
                      ? 'Trial (akses Pro)'
                      : a.isExpired
                      ? 'Tidak ada paket aktif'
                      : 'Paket ${a.planNama}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (a != null)
            Text(
              a.isExpired
                  ? 'Berakhir $until. Data tetap bisa dilihat, tetapi transaksi baru dan fitur paket terkunci.'
                  : 'Berlaku sampai $until (${a.daysLeft} hari lagi)',
              style: const TextStyle(fontSize: 13, color: AppPalette.ink),
            ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final SubscriptionPlan plan;
  final bool isCurrent;
  final String? priceLabel;
  final int months;
  final String buyLabel;
  final VoidCallback? onBuy;

  const _PlanCard({
    required this.plan,
    required this.isCurrent,
    required this.priceLabel,
    required this.months,
    required this.buyLabel,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    final features = [
      'Transaksi tanpa batas',
      plan.maxPegawai == 0
          ? 'Pegawai tanpa batas'
          : 'Maksimal ${plan.maxPegawai} pegawai',
      ...plan.features.map((f) => featureLabels[f] ?? f),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrent ? AppPalette.primary : AppPalette.primaryBorder,
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.nama,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
              ),
              if (isCurrent)
                const Text(
                  'Paket saat ini',
                  style: TextStyle(
                    color: AppPalette.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            priceLabel == null ? '–' : '$priceLabel / $months bulan',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppPalette.primaryDeep,
            ),
          ),
          const SizedBox(height: 10),
          ...features.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppPalette.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: onBuy,
              child: Text(buyLabel),
            ),
          ),
        ],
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
        color: AppPalette.primaryPale,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: AppPalette.ink),
      ),
    );
  }
}
