import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../shared/widgets/currency_formatter.dart';
import '../../../shared/widgets/app_shimmer.dart';
import '../../../core/utils/api_client.dart';
import '../../../core/utils/auth_storage.dart';
import '../../../core/theme/app_font.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/models/customer_model.dart';
import '../../../providers/customer_provider.dart';
import 'customer_deposit_screen.dart';
import 'package:provider/provider.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'manage_customer_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomerDetailScreen extends StatefulWidget {
  final Customer customer;
  const CustomerDetailScreen({super.key, required this.customer});

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  late Customer customer;

  Map<String, dynamic>? _ringkasan;
  bool _ringkasanLoading = true;
  String? _ringkasanError;

  @override
  void initState() {
    super.initState();
    customer = widget.customer;
    _loadRingkasan();
  }

  Future<void> _loadRingkasan() async {
    setState(() {
      _ringkasanLoading = true;
      _ringkasanError = null;
    });
    try {
      final res = await ApiClient.get(
        '/pelanggan/${customer.id}/ringkasan',
        token: AuthStorage.token,
      );
      final body = jsonDecode(res.body);
      if (!mounted) return;
      if (res.statusCode != 200 || body is! Map || body['data'] is! Map) {
        setState(() {
          _ringkasan = null;
          _ringkasanError =
              'Gagal memuat (${res.statusCode}). Ketuk untuk coba lagi.';
          _ringkasanLoading = false;
        });
        return;
      }
      setState(() {
        _ringkasan = Map<String, dynamic>.from(body['data'] as Map);
        _ringkasanLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ringkasan = null;
        _ringkasanError = 'Gagal memuat data. Ketuk untuk coba lagi.';
        _ringkasanLoading = false;
      });
    }
  }

  String _rp(dynamic v) {
    final n = (v is num) ? v.toDouble() : 0.0;
    return CurrencyFormatter.formatToRupiah(n);
  }

  String _tgl(dynamic v) {
    final dt = v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
    if (dt == null) return '-';
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  /// Placeholder shimmer untuk baris ringkasan saat data sedang dimuat.
  Widget _ringkasanSkeleton() => AppShimmer(
    child: Column(
      children: [
        for (final w in const [180.0, 140.0, 160.0, 120.0])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                AppSkeletonBox(width: w, height: 12, radius: 6),
                const Spacer(),
                AppSkeletonBox(width: 80, height: 12, radius: 6),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _ringkasanErrorTile() => InkWell(
    onTap: _loadRingkasan,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.refresh_rounded,
            size: 18,
            color: AppPalette.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _ringkasanError ?? '',
              style: const TextStyle(fontSize: 13, color: AppPalette.primary),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _statsCard() {
    final r = _ringkasan ?? const {};
    int n(String k) => (r[k] is num) ? (r[k] as num).toInt() : 0;

    Widget stat(String value, String label, Color color) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: AppFont.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF6B7280),
              fontWeight: AppFont.w600,
            ),
          ),
        ],
      ),
    );

    Widget divider() =>
        Container(width: 1, height: 36, color: const Color(0xFFF1F3F7));

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDEFF3)),
      ),
      child: _ringkasanLoading
          ? AppShimmer(
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    const Expanded(
                      child: Center(
                        child: AppSkeletonBox(width: 60, height: 40, radius: 8),
                      ),
                    ),
                ],
              ),
            )
          : _ringkasanError != null
          ? _ringkasanErrorTile()
          : Row(
              children: [
                stat('${n('jumlah_transaksi')}', 'Transaksi', AppPalette.ink),
                divider(),
                stat(
                  '${n('pesanan_selesai')}',
                  'Selesai',
                  const Color(0xFF16A34A),
                ),
                divider(),
                stat('${n('pesanan_batal')}', 'Dibatalkan', AppPalette.primary),
              ],
            ),
    );
  }

  Widget _keuanganCard() {
    final r = _ringkasan ?? const {};
    Widget line(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: bold ? AppPalette.ink : const Color(0xFF6B7280),
                fontWeight: bold ? AppFont.w800 : AppFont.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: AppDecorations.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Data Keuangan',
            style: TextStyle(fontWeight: AppFont.w800, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (_ringkasanLoading)
            _ringkasanSkeleton()
          else if (_ringkasanError != null)
            _ringkasanErrorTile()
          else ...[
            line('Tagihan Belum Lunas', _rp(r['tagihan_belum_lunas'] ?? 0)),
            line('Nominal Seluruh Transaksi', _rp(r['nominal_seluruh'] ?? 0)),
            line(
              'Total Nominal Transaksi Selesai',
              _rp(r['nominal_selesai'] ?? 0),
            ),
            line('Total Nominal Transaksi Batal', _rp(r['nominal_batal'] ?? 0)),
          ],
        ],
      ),
    );
  }

  Widget _transaksiCard() {
    final r = _ringkasan ?? const {};
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF6B7280),
                fontWeight: AppFont.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: AppDecorations.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Data Transaksi',
            style: TextStyle(fontWeight: AppFont.w800, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (_ringkasanLoading)
            _ringkasanSkeleton()
          else if (_ringkasanError != null)
            _ringkasanErrorTile()
          else ...[
            line('Tanggal Transaksi Awal', _tgl(r['transaksi_awal'])),
            line('Tanggal Transaksi Terakhir', _tgl(r['transaksi_terakhir'])),
            line('Jumlah Transaksi', '${r['jumlah_transaksi'] ?? 0}'),
          ],
        ],
      ),
    );
  }

  /// ID yang sama dengan daftar pelanggan (kode), agar tidak beda antar layar.
  String get displayId {
    if (customer.kode.trim().isNotEmpty) return customer.kode.trim();
    final raw = customer.id.trim();
    return raw.length <= 5 ? raw : raw.substring(raw.length - 5);
  }

  Future<void> _sendBirthdayGreeting() async {
    final digits = customer.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      final updated = await Navigator.push<Customer>(
        context,
        MaterialPageRoute(
          builder: (_) => ManageCustomerScreen(existingCustomer: customer),
        ),
      );
      if (mounted && updated != null) setState(() => customer = updated);
      return;
    }
    final phone = digits.startsWith('0')
        ? '62${digits.substring(1)}'
        : digits.startsWith('8')
        ? '62$digits'
        : digits;
    final firstName = customer.name.trim().split(RegExp(r'\s+')).first;
    final uri = Uri.https('wa.me', '/$phone', {
      'text':
          'Selamat ulang tahun, Kak $firstName! 🎉 Semoga sehat, bahagia, dan segala urusannya lancar. Salam hangat dari kami.',
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      CustomToast.show(
        context,
        message: 'WhatsApp tidak dapat dibuka.',
        isError: true,
      );
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Hapus Pelanggan?'),
        content: Text("Yakin ingin menghapus pelanggan '${customer.name}'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('BATAL'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
            ),
            child: const Text('HAPUS', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final res = await context.read<CustomerProvider>().deleteCustomer(
      customer.id,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      CustomToast.show(context, message: 'Pelanggan berhasil dihapus');
      Navigator.pop(context, true);
    } else {
      CustomToast.show(
        context,
        message: res['message']?.toString() ?? 'Gagal menghapus pelanggan',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final systemBottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        title: const Text('Detail Pelanggan'),
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          _profileHeader(),
          const SizedBox(height: 16),
          _statsCard(),
          if (customer.isBirthdayToday) ...[
            const SizedBox(height: 16),
            _birthdayCard(),
          ],
          const SizedBox(height: 24),
          _informationCard(),
          const SizedBox(height: 16),
          _keuanganCard(),
          const SizedBox(height: 16),
          _transaksiCard(),
        ],
      ),
      // Keep an explicit visual gap above Android's navigation bar. Some
      // emulator/device configurations report an inset of zero while drawing
      // the system bar on top of the app.
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE8EDF0))),
        ),
        padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + systemBottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (customer.isBirthdayToday) ...[
              ElevatedButton.icon(
                onPressed: _sendBirthdayGreeting,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(
                  customer.phone.trim().isEmpty
                      ? 'Lengkapi Nomor WhatsApp'
                      : 'Ucapkan via WhatsApp',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _confirmDelete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Hapus'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.primary,
                      side: const BorderSide(color: AppPalette.primary),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            CustomerDepositScreen(customer: customer),
                      ),
                    ),
                    icon: const Icon(Icons.savings_outlined, size: 18),
                    label: const Text('Deposit'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF16A568),
                      side: const BorderSide(color: Color(0xFF16A568)),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () async {
                final updated = await Navigator.push<Customer>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ManageCustomerScreen(existingCustomer: customer),
                  ),
                );
                if (!mounted || updated == null) return;
                setState(() => customer = updated);
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit Pelanggan'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _birthdayCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4E8),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFFFD6AE)),
    ),
    child: const Row(
      children: [
        Text('🎂', style: TextStyle(fontSize: 26)),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ulang tahun hari ini',
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 15,
                  fontWeight: AppFont.w700,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Kirim ucapan untuk menjaga hubungan dengan pelanggan.',
                style: TextStyle(color: AppPalette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _profileHeader() => Row(
    children: [
      Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(
          color: Color(0xFFFFE5DD),
          shape: BoxShape.circle,
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Image.asset(
            customerAvatarAsset(customer.gender),
            fit: BoxFit.contain,
          ),
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              customer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppPalette.ink,
                fontSize: 19,
                height: 1.2,
                fontWeight: AppFont.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'ID #$displayId',
              style: const TextStyle(
                color: AppPalette.muted,
                fontSize: 13,
                fontWeight: AppFont.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              customer.phone.trim().isEmpty
                  ? 'No. WA belum diisi'
                  : customer.formattedPhone,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppPalette.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _informationCard() => Container(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
    decoration: AppDecorations.card(radius: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppPalette.primaryPale,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.badge_outlined,
                color: AppPalette.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Informasi Pelanggan',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _infoRow(Icons.location_on_outlined, 'Alamat', customer.address),
        _infoRow(Icons.wc_outlined, 'Jenis Kelamin', customer.genderLong),
        _infoRow(Icons.cake_outlined, 'Umur', customer.displayAge),
        _infoRow(
          Icons.calendar_today_outlined,
          'Tanggal Lahir',
          customer.formattedBirthDate,
        ),
        _infoRow(
          Icons.person_add_alt_1_outlined,
          'Terdaftar Sejak',
          customer.formattedRegisteredAt,
        ),
        _infoRow(
          Icons.history_rounded,
          'Transaksi Terakhir',
          customer.formattedLastTransactionAt,
          last: true,
        ),
      ],
    ),
  );

  Widget _infoRow(
    IconData icon,
    String label,
    String value, {
    bool last = false,
  }) => Padding(
    padding: EdgeInsets.only(bottom: last ? 8 : 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: Color(0xFFFFF3EF),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: AppPalette.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 13, color: AppPalette.muted),
              ),
              const SizedBox(height: 2),
              Text(
                value.trim().isEmpty ? 'Belum diisi' : value,
                style: TextStyle(
                  fontSize: 14,
                  color: value.trim().isEmpty
                      ? AppPalette.muted
                      : AppPalette.ink,
                  fontWeight: AppFont.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
