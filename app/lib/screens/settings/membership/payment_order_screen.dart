import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/api_client.dart';
import '../../../core/utils/image_picker_helper.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/subscription_provider.dart';
import '../../../shared/widgets/custom_toast.dart';

/// Detail order pembayaran membership langsung (Android):
/// - MANUAL: rekening tujuan, nominal + kode unik, upload bukti transfer.
/// - MIDTRANS: buka halaman bayar Midtrans, status disinkron saat app aktif lagi.
class PaymentOrderScreen extends StatefulWidget {
  final PaymentOrder order;
  final String planName;

  const PaymentOrderScreen({
    super.key,
    required this.order,
    required this.planName,
  });

  @override
  State<PaymentOrderScreen> createState() => _PaymentOrderScreenState();
}

class _PaymentOrderScreenState extends State<PaymentOrderScreen>
    with WidgetsBindingObserver {
  late PaymentOrder _order = widget.order;
  bool _busy = false;
  final _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  final _dateFmt = DateFormat('d MMM yyyy, HH:mm', 'id_ID');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Kembali dari browser Midtrans → cek status pembayaran.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_order.isManual &&
        _order.isPending) {
      _refresh(silent: true);
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    setState(() => _busy = true);
    final updated = await context.read<SubscriptionProvider>().refreshOrder(
      _order.id,
      _order.outletId,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) _order = updated;
    });
    if (updated?.isPaid == true) {
      CustomToast.show(
        context,
        message: 'Pembayaran diterima, membership aktif',
      );
    } else if (!silent && updated != null) {
      CustomToast.show(context, message: updated.statusLabel);
    }
  }

  Future<void> _openMidtrans() async {
    final uri = Uri.tryParse(_order.redirectUrl);
    if (uri == null || _order.redirectUrl.isEmpty) {
      CustomToast.show(
        context,
        message: 'Link pembayaran tidak tersedia',
        isError: true,
      );
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      CustomToast.show(
        context,
        message: 'Gagal membuka halaman pembayaran',
        isError: true,
      );
    }
  }

  Future<void> _uploadProof() async {
    final file = await ImagePickerHelper.showImageSourceDialog(context);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    final (updated, message) = await context
        .read<SubscriptionProvider>()
        .uploadProof(order: _order, file: file);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) _order = updated;
    });
    CustomToast.show(context, message: message, isError: updated == null);
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan order?'),
        content: const Text('Jangan batalkan bila kamu sudah mentransfer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = await context.read<SubscriptionProvider>().cancelOrder(_order);
    if (!mounted) return;
    if (done) {
      Navigator.pop(context);
    } else {
      CustomToast.show(
        context,
        message: 'Order tidak bisa dibatalkan',
        isError: true,
      );
    }
  }

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    CustomToast.show(context, message: '$label disalin');
  }

  @override
  Widget build(BuildContext context) {
    final accounts = context
        .watch<SubscriptionProvider>()
        .paymentOptions
        .bankAccounts;
    final o = _order;
    return Scaffold(
      appBar: AppBar(
        title: Text(o.isManual ? 'Transfer Bank' : 'Pembayaran Midtrans'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusBanner(order: o),
            const SizedBox(height: 16),
            _Card(
              children: [
                _Row('Paket', '${widget.planName} · ${o.durationMonths} bulan'),
                _Row('No. order', o.id, onCopy: () => _copy(o.id, 'No. order')),
                if (o.expiresAt != null && o.isPending)
                  _Row('Bayar sebelum', _dateFmt.format(o.expiresAt!)),
              ],
            ),
            const SizedBox(height: 12),
            if (o.isManual) ...[
              _Card(
                children: [
                  const Text(
                    'Transfer tepat sebesar',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _rupiah.format(o.amount),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded),
                        onPressed: () => _copy('${o.amount}', 'Nominal'),
                      ),
                    ],
                  ),
                  Text(
                    'Termasuk kode unik ${o.uniqueCode} agar pembayaranmu mudah dicocokkan.',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final a in accounts) ...[
                _Card(
                  children: [
                    Text(
                      a.bank,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            a.number,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded),
                          onPressed: () => _copy(a.number, 'No. rekening'),
                        ),
                      ],
                    ),
                    Text(
                      'a.n. ${a.name}',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (o.proofUrl.isNotEmpty) ...[
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    ApiClient.resolveUploadUrl(o.proofUrl),
                    height: 220,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 20),
            if (o.canUploadProof)
              FilledButton.icon(
                onPressed: _busy ? null : _uploadProof,
                icon: const Icon(Icons.upload_rounded),
                label: Text(
                  o.isRejected
                      ? 'Unggah ulang bukti transfer'
                      : 'Unggah bukti transfer',
                ),
              ),
            if (!o.isManual && o.isPending) ...[
              FilledButton.icon(
                onPressed: _busy ? null : _openMidtrans,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Bayar sekarang'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => _refresh(),
                child: const Text('Saya sudah bayar, cek status'),
              ),
            ],
            if (o.isPending || o.isRejected) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : _cancel,
                child: const Text('Batalkan order'),
              ),
            ],
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final PaymentOrder order;
  const _StatusBanner({required this.order});

  @override
  Widget build(BuildContext context) {
    final (color, icon, detail) = switch (order.status) {
      'PAID' => (
        Colors.green,
        Icons.check_circle_rounded,
        'Membership outlet sudah aktif.',
      ),
      'WAITING_REVIEW' => (
        Colors.orange,
        Icons.hourglass_top_rounded,
        'Admin sedang memeriksa bukti transfer. Biasanya selesai di jam kerja.',
      ),
      'REJECTED' => (
        Colors.red,
        Icons.error_rounded,
        order.rejectReason.isEmpty
            ? 'Silakan unggah ulang bukti.'
            : order.rejectReason,
      ),
      'EXPIRED' || 'CANCELLED' => (
        Colors.grey,
        Icons.block_rounded,
        'Order ini sudah tidak berlaku. Buat order baru dari halaman Membership.',
      ),
      _ => (
        Colors.blue,
        Icons.info_rounded,
        order.isManual
            ? 'Transfer sesuai nominal, lalu unggah bukti transfer.'
            : 'Selesaikan pembayaran di halaman Midtrans.',
      ),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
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
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                const SizedBox(height: 2),
                Text(detail, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6E8EC)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onCopy;
  const _Row(this.label, this.value, {this.onCopy});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        if (onCopy != null)
          InkWell(
            onTap: onCopy,
            child: const Icon(Icons.copy_rounded, size: 16),
          ),
      ],
    ),
  );
}
