import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/setting_nota_model.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/nota_text_builder.dart';
import 'package:piposmart_pro/shared/widgets/nota_qr.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Struk Digital model invoice (seperti Piposmart lama): kop outlet + QR,
/// info order & pelanggan, tabel layanan, syarat, ringkasan total dan
/// pembayaran. Dipakai sebagai gambar yang dikirim ke WhatsApp.
class NotaDigitalInvoice extends StatelessWidget {
  final Map snapshot;
  final Customer? customer;
  final NotaSettings? nota;

  const NotaDigitalInvoice({
    super.key,
    required this.snapshot,
    required this.customer,
    this.nota,
  });

  static const _red = Color(0xFFC8102E);
  static const _ink = Color(0xFF1F2937);
  static const _muted = Color(0xFF6B7280);
  static const _grey = Color(0xFFE5E7EB);

  static double _d(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().replaceAll(RegExp(r'[^0-9.\-]'), '')) ??
        0;
  }

  static String _rp(double v) =>
      NumberFormat.decimalPattern('id').format(v.round());

  static String _qty(double q) =>
      q % 1 == 0 ? q.toInt().toString() : q.toString().replaceAll('.', ',');

  static String _date(dynamic raw, DateFormat f) {
    if (raw == null) return '-';
    try {
      final dt = raw is DateTime ? raw : DateTime.parse(raw.toString());
      return f.format(dt);
    } catch (_) {
      return '-';
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('EEEE, dd MM yyyy HH:mm', 'id');
    final outletName = nota?.cnNamaOutlet ?? 'Piposmart Pro Laundry';
    final alamat = nota?.cnAlamat ?? '';
    final kontak = nota?.cnKontak ?? '';

    final trxCode =
        (snapshot['tr_id'] ??
                snapshot['tr_code'] ??
                snapshot['transaction_code'] ??
                '-')
            .toString();
    final details = (snapshot['details'] as List? ?? [])
        .whereType<Map>()
        .toList();

    final customerName =
        customer?.name ??
        (snapshot['customer_name'] ?? snapshot['pelanggan'] ?? '-').toString();
    final customerPhone =
        (customer?.phone.isNotEmpty == true
                ? customer!.phone
                : snapshot['customer_phone'] ??
                      snapshot['pelanggan_no_hp'] ??
                      snapshot['no_hp'] ??
                      '-')
            .toString();
    final customerAddress =
        (customer?.address ??
                snapshot['customer_address'] ??
                snapshot['pelanggan_alamat'] ??
                '-')
            .toString();

    final orderStatus =
        (snapshot['tr_status'] ??
                snapshot['status_order'] ??
                snapshot['status'] ??
                'Diterima')
            .toString();

    final created = _date(snapshot['tr_created'] ?? snapshot['created_at'], f);
    final ready = details.isEmpty
        ? '-'
        : _date(details.first['ready_at'] ?? details.first['dtr_ready_at'], f);

    final grandTotal = _d(
      snapshot['tr_total'] ??
          snapshot['grand_total'] ??
          snapshot['total_akhir'],
    );
    final discount = _d(
      snapshot['tr_diskon'] ??
          snapshot['discount_amount'] ??
          snapshot['potongan_diskon'],
    );
    final jemputAntar =
        _d(snapshot['jemput_biaya']) + _d(snapshot['antar_biaya']);
    final statusBayar =
        (snapshot['tr_status_pembayaran'] ??
                snapshot['payment_status'] ??
                snapshot['status_pembayaran'] ??
                '')
            .toString()
            .trim()
            .toLowerCase();
    final isLunas = statusBayar == 'lunas';
    final dp = _d(snapshot['tr_dp'] ?? snapshot['dp_amount']);
    final dibayar = isLunas
        ? grandTotal
        : _d(snapshot['tr_bayar'] ?? snapshot['paid_amount'] ?? dp);
    final sisa = (grandTotal - dibayar).clamp(0, double.infinity).toDouble();
    final cash = _d(snapshot['tr_cash'] ?? snapshot['cash_received']);
    final kembalian = cash > dibayar ? cash - dibayar : 0.0;

    final statusBayarLabel = isLunas
        ? 'LUNAS'
        : dibayar > 0
        ? 'DP / BELUM LUNAS'
        : 'BELUM LUNAS';
    final statusBayarColor = isLunas ? const Color(0xFF15803D) : _red;

    final logoUrl =
        ((nota?.cnLogo.isNotEmpty ?? false) && (nota?.cnSettLogo ?? true))
        ? ApiClient.resolveImageVariantUrl(nota!.cnLogo, width: 240)
        : null;

    final parfumNama =
        (snapshot['parfum_nama'] ?? snapshot['nama_parfum'] ?? '')
            .toString()
            .trim();
    final jemputBiaya = _d(snapshot['jemput_biaya']);
    final jemputAlamat = (snapshot['jemput_alamat'] ?? '').toString().trim();
    final antarBiaya = _d(snapshot['antar_biaya']);
    final rakNama = (snapshot['rak_nama'] ?? '').toString().trim();
    final metodeBayar = NotaTextBuilder.resolveMetodeBayarLabel(snapshot);
    final rounding = _d(snapshot['tr_rounding']);
    final antarAlamat = (snapshot['antar_alamat'] ?? '').toString().trim();
    final hasPengiriman =
        jemputBiaya > 0 ||
        jemputAlamat.isNotEmpty ||
        antarBiaya > 0 ||
        antarAlamat.isNotEmpty;
    final rawWashedItems = snapshot['optional_items'] ?? snapshot['items'];
    final washedItems = rawWashedItems is List
        ? rawWashedItems
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((e) => (e['name'] ?? '').toString().trim().isNotEmpty)
              .toList()
        : <Map<String, dynamic>>[];
    final washedGroups = <String, List<Map<String, dynamic>>>{};
    for (final item in washedItems) {
      final svc = (item['service_name'] ?? '').toString().trim();
      washedGroups.putIfAbsent(svc, () => []).add(item);
    }
    final catatan = (snapshot['catatan'] ?? snapshot['notes'] ?? '')
        .toString()
        .trim();

    final syarat = (nota?.cnFooterNota ?? '').trim();
    final showQr = (nota?.cnSettQr ?? true) && trxCode != '-';

    return Material(
      color: Colors.white,
      child: SizedBox(
        width: 520,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Kop outlet + QR ──
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (logoUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: AppCachedNetworkImage(
                          imageUrl: logoUrl,
                          fit: BoxFit.cover,
                          errorWidget: const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          outletName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                        if (alamat.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(alamat, style: _small),
                        ],
                        if (kontak.isNotEmpty) Text(kontak, style: _small),
                      ],
                    ),
                  ),
                  if (showQr) NotaQr(snapshot: snapshot, size: 78),
                ],
              ),
              const SizedBox(height: 18),

              // ── Info order + pelanggan ──
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 11,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order Id: $trxCode',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _red,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _kv('Tgl Transaksi', created, labelW: 84),
                        _kv('Tgl Est. Selesai', ready, labelW: 84),
                        _kv('Status Order', orderStatus, labelW: 84),
                        _kv('Status Bayar', statusBayarLabel, labelW: 84),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 8,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _grey,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ditujukan Kpd:',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _kv('Pelanggan', customerName, labelW: 64),
                          _kv('Handphone', customerPhone, labelW: 64),
                          _kv('Alamat', customerAddress, labelW: 64),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ── Detail layanan: dua kolom (kiri: layanan, kanan: pengiriman) ──
              if (parfumNama.isNotEmpty ||
                  rakNama.isNotEmpty ||
                  metodeBayar.isNotEmpty ||
                  catatan.isNotEmpty ||
                  jemputBiaya > 0 ||
                  jemputAlamat.isNotEmpty ||
                  antarBiaya > 0 ||
                  antarAlamat.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (parfumNama.isNotEmpty)
                              _kv('Jenis parfum', parfumNama, labelW: 84),
                            if (rakNama.isNotEmpty)
                              _kv('Rak', rakNama, labelW: 84),
                            if (metodeBayar.isNotEmpty)
                              _kv('Metode bayar', metodeBayar, labelW: 84),
                            if (snapshot['deposit_info'] is Map) ...[
                              _kv(
                                'Deposit awal',
                                _depositText(
                                  snapshot['deposit_info']['awal'],
                                  snapshot['deposit_info']['tipe'],
                                ),
                                labelW: 84,
                              ),
                              _kv(
                                'Pemakaian',
                                _depositText(
                                  snapshot['deposit_info']['pemakaian'],
                                  snapshot['deposit_info']['tipe'],
                                ),
                                labelW: 84,
                              ),
                              _kv(
                                'Sisa deposit',
                                _depositText(
                                  snapshot['deposit_info']['sisa'],
                                  snapshot['deposit_info']['tipe'],
                                ),
                                labelW: 84,
                              ),
                            ],
                            if (catatan.isNotEmpty)
                              _kv('Catatan', catatan, labelW: 84),
                          ],
                        ),
                      ),
                      if (hasPengiriman) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (jemputBiaya > 0 ||
                                  jemputAlamat.isNotEmpty) ...[
                                _kv(
                                  'Jemput',
                                  'Rp. ${_rp(jemputBiaya)}',
                                  labelW: 84,
                                ),
                                if (jemputAlamat.isNotEmpty)
                                  _kv(
                                    'Alamat jemput',
                                    jemputAlamat,
                                    labelW: 84,
                                  ),
                              ],
                              if (antarBiaya > 0 || antarAlamat.isNotEmpty) ...[
                                _kv(
                                  'Antar',
                                  'Rp. ${_rp(antarBiaya)}',
                                  labelW: 84,
                                ),
                                if (antarAlamat.isNotEmpty)
                                  _kv('Alamat antar', antarAlamat, labelW: 84),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 14),

              // ── Tabel layanan (hanya jika ada layanan) ──
              if (details.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                  child: _tableRow([
                    'No',
                    'Layanan',
                    'Varian',
                    'Qty',
                    'Harga',
                    'Subtotal',
                  ], header: true),
                ),
                for (var i = 0; i < details.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFEEF0F4), width: 1),
                      ),
                    ),
                    child: () {
                      final d = details[i];
                      final qty = _d(d['dtr_qty'] ?? d['qty']);
                      final sub = _d(d['dtr_subtotal'] ?? d['subtotal']);
                      final satuan = (d['dtr_satuan'] ?? d['satuan'] ?? '')
                          .toString();
                      return _tableRow([
                        '${i + 1}',
                        (d['nama_layanan'] ??
                                d['dtr_nama_layanan'] ??
                                d['nama_kategori'] ??
                                '-')
                            .toString(),
                        (d['nama_varian'] ??
                                d['dtr_nama_varian'] ??
                                d['varian'] ??
                                d['nama_kategori'] ??
                                '-')
                            .toString(),
                        '${_qty(qty)} $satuan'.trim(),
                        'Rp. ${_rp(qty == 0 ? 0 : sub / qty)}',
                        'Rp. ${_rp(sub)}',
                      ]);
                    }(),
                  ),
              ],
              const SizedBox(height: 16),

              // ── Item yang dicuci (per item, dikelompokkan per layanan) ──
              if (washedItems.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  decoration: const BoxDecoration(
                    color: _grey,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Item yang dicuci',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: 60,
                        child: Text(
                          'Jumlah',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                for (final group in washedGroups.entries) ...[
                  if (group.key.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      color: const Color(0xFFF9FAFB),
                      child: Text(
                        group.key,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: _muted,
                        ),
                      ),
                    ),
                  for (final item in group.value)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFEEF0F4)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['name'].toString(),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: _ink,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 60,
                            child: Text(
                              '${_qty(_d(item['qty']))} pcs',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: _ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 16),
              ],

              // ── Syarat + ringkasan ──
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (syarat.isNotEmpty) ...[
                          const Text(
                            'Syarat dan Ketentuan',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(syarat, style: _small),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 190,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _box(const Color(0xFFDCFCE7), [
                          if (jemputBiaya > 0) _money('Jemput', jemputBiaya),
                          if (antarBiaya > 0) _money('Antar', antarBiaya),
                          _money('Diskon', discount),
                          if (rounding != 0) _money('Pembulatan', rounding),
                          _money('Total', grandTotal, bold: true),
                        ]),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Pembayaran',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: _ink,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusBayarColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                statusBayarLabel,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: statusBayarColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _box(const Color(0xFFF1F2F4), [
                          _money('Total Bayar', dibayar),
                          _money('Sisa Bayar', sisa),
                          _money('Kembalian', kembalian),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Center(
                child: Text.rich(
                  TextSpan(
                    text: 'Powered by ',
                    style: TextStyle(fontSize: 10.5, color: _muted),
                    children: [
                      TextSpan(
                        text: 'Piposmart Pro',
                        style: TextStyle(
                          color: _red,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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

  static const _small = TextStyle(fontSize: 10.5, color: _muted, height: 1.4);

  Widget _kv(String k, String v, {double labelW = 96}) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: labelW,
          child: Text(k, style: _small),
        ),
        Text(': ', style: _small),
        Expanded(
          child: Text(
            v,
            style: const TextStyle(fontSize: 10.5, color: _ink, height: 1.4),
          ),
        ),
      ],
    ),
  );

  static const _flex = [2, 4, 4, 3, 5, 5];

  Widget _tableRow(List<String> cells, {bool header = false}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < cells.length; i++)
        Expanded(
          flex: _flex[i],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _isMoneyCell(cells[i], i, header)
                ? _moneyCell(cells[i], header)
                : Text(
                    cells[i],
                    textAlign: i >= 3 ? TextAlign.right : TextAlign.left,
                    // Kolom "No" tidak boleh terpotong ke baris kedua.
                    softWrap: i != 0,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _ink,
                      fontWeight: header ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
          ),
        ),
    ],
  );

  /// Kolom Harga dan Subtotal: "Rp." di kiri, angka rata kanan, seperti
  /// ringkasan pembayaran di bawah.
  /// Header Harga/Subtotal memakai tata letak yang sama dengan isinya, dengan
  /// "Rp." tak terlihat, agar judul rata kanan tepat di atas angka.
  bool _isMoneyCell(String text, int index, bool header) =>
      index >= 4 && (header || text.startsWith('Rp. '));

  Widget _moneyCell(String text, bool header) {
    final style = TextStyle(
      fontSize: 10.5,
      color: _ink,
      fontWeight: header ? FontWeight.w800 : FontWeight.w500,
    );
    final value = header ? text : text.substring(4);
    // "Rp." selalu di posisi kiri yang sama, angka selalu rata kanan di tepi
    // yang sama, walau nominalnya berbeda panjang.
    return Row(
      children: [
        SizedBox(
          width: 16,
          child: Text(
            'Rp.',
            style: header ? style.copyWith(color: Colors.transparent) : style,
          ),
        ),
        Expanded(
          child: Text(value, textAlign: TextAlign.right, style: style),
        ),
      ],
    );
  }

  Widget _box(Color bg, List<Widget> rows) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Column(children: rows),
  );

  Widget _money(String label, double v, {bool bold = false}) {
    final style = TextStyle(
      fontSize: 11,
      color: _ink,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text('Rp.', style: style),
          SizedBox(
            width: 62,
            child: Text(_rp(v), textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

String _depositText(Object? value, Object? tipe) {
  final number = value is num
      ? value.toDouble()
      : double.tryParse('$value') ?? 0;
  if ('$tipe' == 'KG') {
    return '${number.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')} kg';
  }
  return CurrencyFormatter.formatToRupiah(number);
}
