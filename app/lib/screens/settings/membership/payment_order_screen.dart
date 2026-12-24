import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/events/app_events.dart';
import '../../../core/theme/app_font.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/api_client.dart';
import '../../../core/utils/image_picker_helper.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/subscription_provider.dart';
import '../../../shared/widgets/custom_toast.dart';

const Color _ink = Color(0xFF17181C);
const Color _muted = Color(0xFF6B6F76);
const Color _line = Color(0xFFEEF0F3);

/// Detail order pembayaran membership langsung (Android):
/// - MANUAL: transfer ke rekening, unggah bukti, tunggu verifikasi admin.
/// - DUITKU: bayar di halaman Duitku; status dicek ulang saat app aktif lagi.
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
  Timer? _ticker;
  StreamSubscription<AppEvent>? _eventSub;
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
    // Push/socket membership (lunas, ditolak, saldo masuk) → muat ulang order.
    _eventSub = appEventBus.stream.where((e) => e is MembershipChanged).listen((
      _,
    ) {
      if (mounted && !_busy && !_order.isPaid) {
        _refresh(silent: true);
      }
    });
    // Hitung mundur batas bayar diperbarui tiap menit.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _order.isOpen) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _eventSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Kembali dari browser Duitku → cek status pembayaran.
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
    final wasPaid = _order.isPaid;
    setState(() {
      _busy = false;
      if (updated != null) _order = updated;
    });
    if (updated?.isPaid == true && !wasPaid) {
      CustomToast.show(
        context,
        message: _order.isTopup
            ? 'Pembayaran diterima, saldo bertambah'
            : 'Pembayaran diterima, membership aktif',
      );
    } else if (!silent && updated != null && updated.isPending) {
      CustomToast.show(context, message: 'Pembayaran belum diterima');
    }
  }

  Future<void> _openDuitku() async {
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
    final file = await ImagePickerHelper.showImageSourceDialog(
      context,
      title: 'Unggah bukti transfer',
      subtitle:
          'Pastikan nominal, tanggal, dan rekening tujuan terlihat jelas.',
    );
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
        content: Text(
          _order.isManual
              ? 'Jangan batalkan bila kamu sudah mentransfer. Order yang dibatalkan tidak bisa dipakai lagi.'
              : 'Jangan batalkan bila kamu sudah membayar. Order yang dibatalkan tidak bisa dipakai lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan order'),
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

  /// Sisa waktu bayar, mis. "23 jam 10 menit".
  String? _remaining() {
    final exp = _order.expiresAt;
    if (exp == null || !_order.isPending) return null;
    final d = exp.difference(DateTime.now());
    if (d.isNegative) return 'Waktu bayar habis';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '$h jam $m menit' : '$m menit';
  }

  /// Langkah aktif: 0 bayar/transfer, 1 unggah bukti, 2 verifikasi, 3 selesai.
  int get _step {
    final o = _order;
    if (o.isPaid) return 3;
    if (o.isWaitingReview) return 2;
    if (o.isManual && o.isRejected) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final accounts = context
        .watch<SubscriptionProvider>()
        .paymentOptions
        .bankAccounts;
    final o = _order;
    final closed = o.status == 'EXPIRED' || o.status == 'CANCELLED';

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        title: Text(o.isManual ? 'Transfer Bank' : 'Pembayaran Online'),
        backgroundColor: const Color(0xFFF6F7F9),
        surfaceTintColor: Colors.transparent,
        actions: [
          if (o.isPending || o.isRejected)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'cancel') _cancel();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'cancel', child: Text('Batalkan order')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: _BottomActions(
        busy: _busy,
        primaryLabel: o.isPaid || closed
            ? 'Kembali ke Membership'
            : o.canUploadProof
            ? (o.isRejected
                  ? 'Unggah ulang bukti transfer'
                  : 'Saya sudah transfer, unggah bukti')
            : !o.isManual && o.isPending
            ? 'Bayar sekarang'
            : 'Cek status',
        primaryIcon: o.isPaid || closed
            ? Icons.arrow_back_rounded
            : o.canUploadProof
            ? Icons.upload_rounded
            : !o.isManual && o.isPending
            ? Icons.open_in_new_rounded
            : Icons.refresh_rounded,
        onPrimary: o.isPaid || closed
            ? () => Navigator.pop(context)
            : o.canUploadProof
            ? _uploadProof
            : !o.isManual && o.isPending
            ? _openDuitku
            : () => _refresh(),
        secondaryLabel: !o.isManual && o.isPending
            ? 'Saya sudah bayar, cek status'
            : null,
        onSecondary: () => _refresh(),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _AmountCard(
              order: o,
              planName: widget.planName,
              amount: _rupiah.format(o.amount),
              remaining: _remaining(),
              onCopy: () => _copy('${o.amount}', 'Nominal'),
            ),
            if (o.isRejected) ...[
              const SizedBox(height: 12),
              _Notice(
                color: AppPalette.danger,
                icon: Icons.error_rounded,
                title: 'Bukti transfer ditolak',
                text: o.rejectReason.isEmpty
                    ? 'Periksa nominal dan rekening tujuan, lalu unggah ulang bukti.'
                    : o.rejectReason,
              ),
            ],
            if (closed) ...[
              const SizedBox(height: 12),
              const _Notice(
                color: _muted,
                icon: Icons.block_rounded,
                title: 'Order tidak berlaku lagi',
                text: 'Buat order baru dari halaman Membership.',
              ),
            ],
            if (!closed) ...[
              const SizedBox(height: 16),
              _Steps(
                current: _step,
                steps: o.isManual
                    ? [
                        (
                          'Transfer tepat ${_rupiah.format(o.amount)}',
                          'Ke salah satu rekening di bawah. Kode unik ${o.uniqueCode} membantu kami mencocokkan pembayaranmu.',
                        ),
                        (
                          'Unggah bukti transfer',
                          'Foto atau screenshot bukti dari aplikasi bank.',
                        ),
                        (
                          'Diverifikasi admin',
                          'Biasanya selesai di jam kerja. Kamu akan dapat notifikasi.',
                        ),
                      ]
                    : [
                        (
                          'Lanjut ke halaman pembayaran',
                          'Pilih QRIS, Virtual Account, atau e-wallet.',
                        ),
                        (
                          'Kembali ke aplikasi',
                          'Status dicek otomatis saat kamu kembali.',
                        ),
                        (
                          o.isTopup ? 'Saldo bertambah' : 'Membership aktif',
                          'Langsung setelah pembayaran diterima.',
                        ),
                      ],
              ),
            ],
            if (o.isManual && !closed && !o.isPaid) ...[
              const SizedBox(height: 16),
              const _Heading('Rekening tujuan'),
              const SizedBox(height: 8),
              if (accounts.isEmpty)
                const _Notice(
                  color: AppPalette.warning,
                  icon: Icons.info_outline_rounded,
                  title: 'Rekening belum tersedia',
                  text: 'Hubungi admin Piposmart sebelum mentransfer.',
                )
              else
                for (final a in accounts) ...[
                  _BankCard(
                    account: a,
                    onCopy: () => _copy(a.number, 'No. rekening'),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
            if (o.proofUrl.isNotEmpty) ...[
              const SizedBox(height: 16),
              const _Heading('Bukti transfer'),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  ApiClient.resolveUploadUrl(o.proofUrl),
                  height: 220,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const _Heading('Detail order'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _line),
              ),
              child: Column(
                children: _withDividers([
                  _DetailRow(
                    o.isTopup ? 'Top up' : 'Paket',
                    _orderTitle(o, widget.planName),
                  ),
                  _DetailRow('Metode', o.methodLabel),
                  _DetailRow(
                    'No. order',
                    o.id,
                    onCopy: () => _copy(o.id, 'No. order'),
                  ),
                  if (o.createdAt != null)
                    _DetailRow('Dibuat', _dateFmt.format(o.createdAt!)),
                  if (o.expiresAt != null && o.isPending)
                    _DetailRow('Bayar sebelum', _dateFmt.format(o.expiresAt!)),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu atas: status, nominal besar, dan sisa waktu bayar.
class _AmountCard extends StatelessWidget {
  final PaymentOrder order;
  final String planName;
  final String amount;
  final String? remaining;
  final VoidCallback onCopy;

  const _AmountCard({
    required this.order,
    required this.planName,
    required this.amount,
    required this.remaining,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon) = switch (order.status) {
      'PAID' => (AppPalette.success, Icons.check_circle_rounded),
      'WAITING_REVIEW' => (AppPalette.info, Icons.manage_search_rounded),
      'REJECTED' => (AppPalette.danger, Icons.error_rounded),
      'EXPIRED' || 'CANCELLED' => (_muted, Icons.block_rounded),
      _ => (AppPalette.warning, Icons.schedule_rounded),
    };
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 6),
                Text(
                  order.isPaid
                      ? (order.isTopup
                            ? 'Lunas · saldo bertambah'
                            : 'Lunas · membership aktif')
                      : order.statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w800,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            order.isManual ? 'Total transfer' : 'Total pembayaran',
            style: const TextStyle(fontSize: 12.5, color: _muted),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  amount,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: AppFont.w900,
                    color: _ink,
                  ),
                ),
              ),
              if (order.isManual && order.isOpen)
                TextButton.icon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Salin'),
                ),
            ],
          ),
          Text(
            _orderTitle(order, planName),
            style: const TextStyle(fontSize: 13, color: _muted),
          ),
          if (remaining != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.timer_outlined,
                  size: 16,
                  color: AppPalette.warning,
                ),
                const SizedBox(width: 6),
                Text(
                  'Bayar dalam $remaining',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFont.w700,
                    color: AppPalette.warning,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Langkah bernomor; langkah yang sudah lewat dicentang.
class _Steps extends StatelessWidget {
  final int current;
  final List<(String, String)> steps;

  const _Steps({required this.current, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dot(i),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].$1,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                            color: i <= current ? _ink : _muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          steps[i].$2,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _dot(int i) {
    final done = i < current;
    final active = i == current;
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppPalette.success
            : active
            ? AppPalette.primary
            : const Color(0xFFF1F2F4),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
          : Text(
              '${i + 1}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: AppFont.w800,
                color: active ? Colors.white : _muted,
              ),
            ),
    );
  }
}

/// Singkatan bank untuk avatar, mis. "BCA" atau "MANDIRI" → "MAND".
String _bankInitials(String bank) {
  final word = bank.trim().split(RegExp(r'\s+')).first;
  return word.length > 4 ? word.substring(0, 4) : word;
}

class _BankCard extends StatelessWidget {
  final BankAccount account;
  final VoidCallback onCopy;

  const _BankCard({required this.account, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _bankInitials(account.bank),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w900,
                color: AppPalette.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.bank,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                Text(
                  account.number,
                  style: const TextStyle(
                    fontSize: 17,
                    letterSpacing: 0.5,
                    fontWeight: AppFont.w800,
                    color: _ink,
                  ),
                ),
                Text(
                  'a.n. ${account.name}',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Salin'),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String text;

  const _Notice({
    required this.color,
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontWeight: AppFont.w800, color: color),
              ),
              const SizedBox(height: 2),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 15, fontWeight: AppFont.w800, color: _ink),
  );
}

/// Sisipkan garis tipis di antara baris detail.
List<Widget> _withDividers(List<Widget> rows) => [
  for (var i = 0; i < rows.length; i++) ...[
    if (i > 0) const Divider(height: 1, thickness: 1, color: _line),
    rows[i],
  ],
];

/// Baris detail: label rata kiri, nilai rata kanan.
class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onCopy;
  const _DetailRow(this.label, this.value, {this.onCopy});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13,
              height: 1.3,
              fontWeight: AppFont.w700,
              color: _ink,
            ),
          ),
        ),
        if (onCopy != null) ...[
          const SizedBox(width: 6),
          InkWell(
            onTap: onCopy,
            borderRadius: BorderRadius.circular(6),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.copy_rounded, size: 16, color: _muted),
            ),
          ),
        ],
      ],
    ),
  );
}

class _BottomActions extends StatelessWidget {
  final bool busy;
  final String primaryLabel;
  final IconData primaryIcon;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback onSecondary;

  const _BottomActions({
    required this.busy,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: busy ? null : onPrimary,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(primaryIcon, size: 20),
                label: Text(
                  primaryLabel,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
            ),
            if (secondaryLabel != null) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: busy ? null : onSecondary,
                child: Text(secondaryLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final _orderRupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

/// Judul order: paket membership, atau nominal top up (+ bonus).
String _orderTitle(PaymentOrder o, String planName) {
  if (!o.isTopup) return '$planName · ${o.durationMonths} bulan';
  final bonus = o.bonus > 0 ? ' + bonus ${_orderRupiah.format(o.bonus)}' : '';
  return 'Saldo ${_orderRupiah.format(o.baseAmount)}$bonus';
}
