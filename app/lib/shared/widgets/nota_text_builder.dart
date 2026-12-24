// nota_text_builder.dart

import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/metode_pembayaran_model.dart';
import 'package:piposmart_pro/data/models/setting_nota_model.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

class NotaTextBuilder {
  /// Baris "Label: nilai". WhatsApp memakai font proporsional, jadi spasi
  /// penyejajar tidak akan rata; cukup titik dua tanpa padding.
  static String _kv(String label, String value) => '$label: $value';

  static String _pad(String label, {int width = 11}) {
    return label.padRight(width);
  }

  // Satu-satunya sumber lebar karakter per ukuran kertas. Dipakai untuk
  // divider, baris info, baris item, dan kolom nominal, supaya semuanya
  // benar-benar sejajar di kertas fisik (harus sinkron dengan lineChars/
  // dividerChars di permission_provider.dart's _buildEscPosBytes).
  static int _charWidth(double? paperWidth) {
    if (paperWidth == null) {
      return 31; // preview WhatsApp (monospace ```)
    }
    if (paperWidth >= 88) {
      return 56;
    }
    if (paperWidth >= 80) {
      return 48;
    }
    return 28;
  }

  static int _dividerWidth(double? paperWidth) => _charWidth(paperWidth);
  static int _lineWidth(double? paperWidth) => _charWidth(paperWidth);
  static int _priceWidth(double? paperWidth) => _charWidth(paperWidth);

  // Lebar kolom label pada blok SubTotal/Total/Diskon/dst dibuat TETAP
  // (tidak dihitung ulang per baris) supaya nilai nominal di semua baris
  // jatuh pada kolom yang sama persis.
  static int _priceLabelWidth(int width) => width >= 48 ? 18 : 12;

  static String _fixedPriceLine(
    String label,
    String value, {
    required int width,
  }) {
    final cleanLabel = label.trim();
    final cleanValue = value.trim();
    final gap = width >= 48 ? 2 : 1;
    final labelWidth = _priceLabelWidth(width);
    final clippedLabel = cleanLabel.length > labelWidth
        ? cleanLabel.substring(0, labelWidth)
        : cleanLabel;
    final valueColumnWidth = width - labelWidth - gap;
    final paddedValue = cleanValue.length < valueColumnWidth
        ? cleanValue.padLeft(valueColumnWidth)
        : cleanValue;
    return '${clippedLabel.padRight(labelWidth)}${' ' * gap}$paddedValue';
  }

  static String _dividerFor(double? paperWidth) =>
      '-' * _dividerWidth(paperWidth);

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static String _rupiahWithoutPrefix(dynamic value) {
    return CurrencyFormatter.formatToRupiah(value).replaceAll('Rp', '').trim();
  }

  static String _paymentMethodId(dynamic method) {
    if (method is PaymentMethod) return method.id.trim().toUpperCase();
    if (method is Map) {
      return (method['id'] ?? method['ID'] ?? '')
          .toString()
          .trim()
          .toUpperCase();
    }
    return '';
  }

  /// Tanggal pembayaran terakhir (format dd/MM/yyyy HH:mm) untuk keterangan LUNAS.
  /// Tanggal pelunasan (dd/MM/yyyy HH:mm) untuk ditampilkan di samping LUNAS.
  static String? lunasDateText(Map snapshot) => _lunasDateText(snapshot);

  static String? _lunasDateText(Map snapshot) {
    final history =
        snapshot['payment_history_full'] as List? ??
        snapshot['payment_history'] as List?;
    if (history == null || history.isEmpty) return null;
    final last = history.last;
    if (last is! Map) return null;
    final raw = (last['tanggal_dp'] ?? last['created_at'] ?? last['paid_at'])
        ?.toString();
    final dt = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return null;
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  /// Label metode bayar untuk nota. Membuang teks Dart mentah ("Instance of ...")
  /// dari snapshot lama, lalu memakai label deposit bila pembayarannya deposit.
  static String resolveMetodeBayarLabel(Map snapshot) {
    final candidates = [
      snapshot['metode_pembayaran_nama'],
      snapshot['payment_method_name'],
      snapshot['metode_nama'],
    ];
    for (final c in candidates) {
      final v = (c ?? '').toString().trim();
      if (v.isNotEmpty && !v.contains('Instance of')) return v;
    }
    final dep = _depositPayment(snapshot);
    if (dep.id == 'DEPOSIT_KG') return 'Deposit Kg';
    if (dep.id == 'DEPOSIT_RUPIAH') return 'Deposit Rupiah';
    return '';
  }

  static ({String id, double usage}) _depositPayment(Map snapshot) {
    String id = _paymentMethodId(snapshot['payment_method']);
    double usage = 0;

    final history =
        snapshot['payment_history_full'] as List? ??
        snapshot['payment_history'] as List?;
    if (history != null) {
      for (final rawEntry in history.reversed) {
        if (rawEntry is! Map) continue;
        final nestedMethod =
            rawEntry['metode_pembayaran'] ?? rawEntry['payment_method'];
        final historyId = _paymentMethodId(nestedMethod).isNotEmpty
            ? _paymentMethodId(nestedMethod)
            : (rawEntry['metode_pembayaran_id'] ??
                      rawEntry['payment_method_id'] ??
                      '')
                  .toString()
                  .trim()
                  .toUpperCase();
        if (historyId != 'DEPOSIT_RUPIAH' && historyId != 'DEPOSIT_KG') {
          continue;
        }
        id = historyId;
        usage = id == 'DEPOSIT_KG'
            ? _toDouble(rawEntry['deposit_usage_amount'])
            : _toDouble(rawEntry['jumlah_dp'] ?? rawEntry['amount']);
        break;
      }
    }

    return (id: id, usage: usage);
  }

  static String _wrapAddress(
    String label,
    String address, {
    int lineWidth = 32,
  }) {
    final int indent = label.length + 2;
    final int contentWidth = lineWidth - indent;

    final words = address.split(' ');
    final lines = <String>[];
    String current = '';

    for (final word in words) {
      if (current.isEmpty) {
        current = word;
      } else if ('$current $word'.length <= contentWidth) {
        current += ' $word';
      } else {
        lines.add(current);
        current = word;
      }
    }

    if (current.isNotEmpty) lines.add(current);

    final buffer = StringBuffer();

    for (int i = 0; i < lines.length; i++) {
      if (i == 0) {
        buffer.writeln('$label: ${lines[i]}');
      } else {
        buffer.writeln(' ' * indent + lines[i]);
      }
    }

    return buffer.toString().trimRight();
  }

  static List<String> _wrapTextByWords(String text, {required int width}) {
    if (text.trim().isEmpty) return const [];
    final words = text.trim().split(RegExp(r'\s+'));
    final lines = <String>[];
    var current = '';

    for (final word in words) {
      if (current.isEmpty) {
        current = word;
        continue;
      }

      final candidate = '$current $word';
      if (candidate.length <= width) {
        current = candidate;
      } else {
        lines.add(current);
        current = word;
      }
    }

    if (current.isNotEmpty) {
      lines.add(current);
    }

    return lines;
  }

  /// Word-wrap teks footer sambil MEMPERTAHANKAN baris baru yang diketik
  /// pengguna (mis. footer berisi poin 1..4, masing-masing di baris sendiri).
  /// Tanpa ini, [_wrapTextByWords] menggabung semua poin jadi satu paragraf
  /// karena menganggap "\n" sebagai spasi biasa.
  static List<String> _wrapFooterLines(String text, {required int width}) {
    final out = <String>[];
    for (final rawLine in text.split('\n')) {
      if (rawLine.trim().isEmpty) {
        out.add(''); // pertahankan baris kosong antar poin
      } else {
        out.addAll(_wrapTextByWords(rawLine, width: width));
      }
    }
    // Rapikan baris kosong menggantung di awal/akhir.
    while (out.isNotEmpty && out.first.isEmpty) {
      out.removeAt(0);
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out;
  }

  static String _justifyBetween(
    String left,
    String right, {
    required int width,
    int minGap = 1,
    String padChar = ' ',
  }) {
    final cleanRight = right.trimLeft();
    var cleanLeft = left.trimRight();

    final maxLeftLen = width - cleanRight.length - minGap;
    if (maxLeftLen < 0) {
      return cleanRight;
    }
    if (cleanLeft.length > maxLeftLen) {
      cleanLeft = cleanLeft.substring(0, maxLeftLen);
    }

    final gap = width - cleanLeft.length - cleanRight.length;
    return '$cleanLeft${padChar * gap}$cleanRight';
  }

  static String _centerBlock(String text, {required int width}) {
    final lines = text.split('\n');
    return lines
        .map((line) => _center(line.trimRight(), width: width))
        .join('\n');
  }

  static String build({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
  }) {
    final body = buildWithFlags(
      snapshot: snapshot,
      customer: customer,
      nota: nota,
      showKasir: nota?.cnSettKasir ?? true,
      showKeterangan: nota?.cnSettKeterangan ?? true,
      footer: _resolveFooter(nota),
      outletName: nota?.cnNamaOutlet ?? 'Piposmart Pro Laundry',
      outletAddress: nota?.cnAlamat ?? '',
      kontakOutlet: nota?.cnKontak ?? '',
    );

    final linkNota = getLinkNota(snapshot);

    return '$body\n-\nLihat Nota : $linkNota';
  }

  /// SATU-SATUNYA perakit pesan WhatsApp (teks). Semua entry-point — modal
  /// selesai transaksi, detail transaksi, dsb — WAJIB lewat sini supaya isi &
  /// urutan (body → footer WA → link) selalu identik dan tidak drift lagi.
  ///
  /// Susunan: body nota + footer WhatsApp ("Terima Kasih") + baris "Lihat Nota".
  ///
  /// Footer nota (cnFooterNota, mis. syarat & ketentuan laundry) ikut
  /// disertakan agar pelanggan bisa membacanya; tetap mengikuti pengaturan
  /// "tampilkan footer nota".
  static String buildWhatsAppMessage({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
  }) {
    final body = buildCustomerStrukWa(
      snapshot: snapshot,
      customer: customer,
      nota: nota,
      showKasir: nota?.cnSettKasir ?? true,
      footer: _resolveFooter(nota),
      outletName: nota?.cnNamaOutlet ?? 'Piposmart Pro Laundry',
      outletAddress: nota?.cnAlamat ?? '',
      kontakOutlet: nota?.cnKontak ?? '',
    );

    // Footer nota sudah masuk ke body; footer WA ditambahkan setelahnya. di atas → body bisa berakhir dengan newline
    // menggantung; rapikan agar tak ada baris kosong sebelum footer WA.
    final trimmedBody = body.trimRight();
    final waFooterText = nota?.whatsappFooterText ?? '';
    final waFooter = waFooterText.isNotEmpty ? '\n$waFooterText' : '';
    final linkNota = '\nLihat Nota : ${getLinkNota(snapshot)}';

    return '$trimmedBody$waFooter$linkNota';
  }

  /// Struk WhatsApp untuk pelanggan: kop outlet, info kode struk, data
  /// pelanggan, daftar layanan, lalu total dan status bayar.
  static String buildCustomerStrukWa({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
    required bool showKasir,
    required String footer,
    required String outletName,
    required String outletAddress,
    required String kontakOutlet,
  }) {
    const sep = '==============================';
    final dateFormat = DateFormat('EEEE,dd/MM/yy HH:mm', 'id');
    String fmtDate(dynamic raw) {
      if (raw == null) return '-';
      final dt = raw is DateTime ? raw : DateTime.tryParse(raw.toString());
      return dt == null ? '-' : dateFormat.format(dt.toLocal());
    }

    final trxCode =
        snapshot['tr_id']?.toString() ??
        snapshot['tr_code']?.toString() ??
        snapshot['transaction_code']?.toString() ??
        '-';
    final kasir =
        snapshot['tr_userupdate']?.toString() ??
        snapshot['kasir_name']?.toString() ??
        '-';
    final customerName =
        customer?.name ??
        snapshot['customer_name']?.toString() ??
        snapshot['pelanggan']?.toString() ??
        '-';
    final details = (snapshot['details'] as List?) ?? const [];

    final grandTotal = _toDouble(
      snapshot['tr_total'] ??
          snapshot['grand_total'] ??
          snapshot['total_akhir'],
    );
    final sisa = _toDouble(
      snapshot['tr_sisa'] ?? snapshot['sisa_bayar'] ?? snapshot['sisa'],
    );
    final paymentStatus =
        (snapshot['tr_status_pembayaran'] ??
                snapshot['payment_status'] ??
                snapshot['status_pembayaran'] ??
                '')
            .toString()
            .toLowerCase();
    final isLunas =
        paymentStatus.contains('lunas') && !paymentStatus.contains('belum');
    final orderStatus =
        (snapshot['tr_status_order'] ??
                snapshot['tr_status'] ??
                snapshot['status_order'] ??
                snapshot['status'] ??
                '')
            .toString()
            .toLowerCase()
            .trim();
    final isSelesai = orderStatus == 'selesai';

    final metode = resolveMetodeBayarLabel(snapshot);

    final out = StringBuffer();
    out.writeln('Aplikasi Piposmart Laundry');
    if (outletName.trim().isNotEmpty) out.writeln(outletName.trim());
    if (outletAddress.trim().isNotEmpty) out.writeln(outletAddress.trim());
    if (kontakOutlet.trim().isNotEmpty) out.writeln(kontakOutlet.trim());
    out.writeln(sep);
    out.writeln(_kv('Kode struk', trxCode));
    if (showKasir) out.writeln(_kv('Kasir', kasir));
    out.writeln(
      _kv('Terima', fmtDate(snapshot['tr_created'] ?? snapshot['created_at'])),
    );
    final readyRaw = details.isNotEmpty && details.first is Map
        ? (details.first['ready_at'] ?? details.first['dtr_ready_at'])
        : null;
    out.writeln(_kv('Est.Ambil', fmtDate(readyRaw)));
    out.writeln(
      _kv(
        'Selesai',
        isSelesai
            ? fmtDate(snapshot['tr_lastupdate'] ?? snapshot['updated_at'])
            : '-',
      ),
    );
    final parfumNama =
        (snapshot['parfum_nama'] ?? snapshot['nama_parfum'] ?? '')
            .toString()
            .trim();
    final rakNama = (snapshot['rak_nama'] ?? '').toString().trim();
    final jemputAlamat = (snapshot['jemput_alamat'] ?? '').toString().trim();
    final antarAlamat = (snapshot['antar_alamat'] ?? '').toString().trim();
    final catatan = (snapshot['catatan'] ?? snapshot['notes'] ?? '')
        .toString()
        .trim();
    final jemputBiaya = _toDouble(snapshot['jemput_biaya']);
    final antarBiaya = _toDouble(snapshot['antar_biaya']);

    out.writeln();
    if (parfumNama.isNotEmpty) out.writeln(_kv('Parfum', parfumNama));
    if (rakNama.isNotEmpty) out.writeln(_kv('Rak', rakNama));
    if (jemputAlamat.isNotEmpty) out.writeln(_kv('Jemput', jemputAlamat));
    if (antarAlamat.isNotEmpty) out.writeln(_kv('Antar', antarAlamat));
    if (catatan.isNotEmpty && (nota?.cnSettKeterangan ?? true)) {
      out.writeln(_kv('Catatan', catatan));
    }
    out.writeln();
    out.writeln('Untuk Customer');
    out.writeln(customerName);
    out.writeln(isLunas ? 'Total Lunas' : 'Total Belum Lunas');
    out.writeln(_rupiahWithoutPrefix(grandTotal));
    out.writeln();
    out.writeln();
    out.writeln(sep);
    for (final d in details) {
      if (d is! Map) continue;
      final name =
          (d['nama_layanan'] ??
                  d['dtr_nama_layanan'] ??
                  d['nama_kategori'] ??
                  '-')
              .toString();
      final qty = _toDouble(d['dtr_qty'] ?? d['qty']);
      final satuan = (d['dtr_satuan'] ?? d['satuan'] ?? '').toString();
      final subtotal = _toDouble(d['dtr_subtotal'] ?? d['subtotal']);
      final unit = qty == 0 ? 0.0 : subtotal / qty;
      final qtyStr = qty % 1 == 0
          ? qty.toInt().toString()
          : qty.toString().replaceAll('.', ',');
      out.writeln(name);
      final durasi = d['duration'] ?? d['durasi'] ?? d['dtr_durasi'];
      final durasiSatuan =
          (d['durationUnit'] ??
                  d['duration_unit'] ??
                  d['durasi_satuan'] ??
                  d['dtr_durasi_satuan'] ??
                  '')
              .toString();
      if ((nota?.cnSettDurasi ?? true) &&
          durasi != null &&
          durasi.toString().isNotEmpty &&
          durasi.toString() != '0') {
        out.writeln('$durasi $durasiSatuan'.trim());
      }
      out.writeln(
        '$qtyStr $satuan x ${_rupiahWithoutPrefix(unit)} = ${_rupiahWithoutPrefix(subtotal)}',
      );
      out.writeln();
    }
    // Item cuci selalu ditampilkan di teks WhatsApp bila ada.
    final washedRaw = snapshot['optional_items'] ?? snapshot['items'];
    final washed = washedRaw is List ? washedRaw : const [];
    final washedRows = washed.whereType<Map>().where(
      (e) => (e['name'] ?? '').toString().trim().isNotEmpty,
    );
    if (washedRows.isNotEmpty) {
      out.writeln(sep);
      out.writeln('Item yang dicuci :');
      final byService = <String, List<Map>>{};
      for (final w in washedRows) {
        final svc = (w['service_name'] ?? '').toString().trim();
        byService.putIfAbsent(svc, () => []).add(w);
      }
      byService.forEach((svc, rows) {
        if (svc.isNotEmpty) out.writeln(svc);
        for (final w in rows) {
          final ket = (w['keterangan'] ?? '').toString().trim();
          out.writeln(
            '- ${w['name']} ${w['qty'] ?? 1} pcs${ket.isNotEmpty ? ' ($ket)' : ''}',
          );
        }
      });
    }
    out.writeln(sep);
    if (jemputBiaya > 0) {
      out.writeln(_kv('Jemput', _rupiahWithoutPrefix(jemputBiaya)));
    }
    if (antarBiaya > 0) {
      out.writeln(_kv('Antar', _rupiahWithoutPrefix(antarBiaya)));
    }
    out.writeln(_kv('Total', _rupiahWithoutPrefix(grandTotal)));
    if (metode.isNotEmpty) out.writeln(_kv('Pembayaran', metode));
    final deposit = snapshot['deposit_info'];
    if (deposit is Map) {
      final isKg = deposit['tipe'] == 'KG';
      String fmt(Object? v) => isKg
          ? '${_toDouble(v).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')} kg'
          : _rupiahWithoutPrefix(_toDouble(v));
      out.writeln(_kv('Deposit Awal', fmt(deposit['awal'])));
      out.writeln(_kv('Pemakaian', fmt(deposit['pemakaian'])));
      out.writeln(_kv('Sisa Deposit', fmt(deposit['sisa'])));
    }
    out.writeln(_kv('Status Bayar', isLunas ? 'Lunas' : 'Belum Lunas'));
    if (sisa > 0) out.writeln(_kv('Sisa', _rupiahWithoutPrefix(sisa)));
    if (footer.trim().isNotEmpty) {
      out.writeln(sep);
      out.writeln(footer.trim());
    }
    return out.toString();
  }

  static String buildForWhatsApp({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
    required bool showKasir,
    required bool showKeterangan,
    required String footer,
    required String outletName,
    required String outletAddress,
    required String kontakOutlet,
  }) {
    return buildWithFlags(
      snapshot: snapshot,
      customer: customer,
      nota: nota,
      showKasir: showKasir,
      showKeterangan: showKeterangan,
      footer: footer,
      outletName: outletName,
      outletAddress: outletAddress,
      kontakOutlet: kontakOutlet,
      usePrintMarkers: false,
    );
  }

  static String buildForPrinterMerchant({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
  }) {
    return buildWithFlags(
      snapshot: snapshot,
      customer: customer,
      nota: nota,
      label: 'Untuk Merchant',
      showKasir: nota?.cnSettKasir ?? true,
      showKeterangan: nota?.cnSettKeterangan ?? true,
      footer: _resolveFooter(nota),
      outletName: nota?.cnNamaOutlet ?? 'Piposmart Pro Laundry',
      outletAddress: nota?.cnAlamat ?? '',
      kontakOutlet: nota?.cnKontak ?? '',
    );
  }

  static String buildForPrinterCustomer({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
    double? paperWidth,
  }) {
    return buildWithFlags(
      snapshot: snapshot,
      customer: customer,
      nota: nota,
      label: 'Untuk Customer',
      showKasir: nota?.cnSettKasir ?? true,
      showKeterangan: nota?.cnSettKeterangan ?? true,
      footer: _resolveFooter(nota),
      outletName: nota?.cnNamaOutlet ?? 'Piposmart Pro Laundry',
      outletAddress: nota?.cnAlamat ?? '',
      kontakOutlet: nota?.cnKontak ?? '',
      paperWidth: paperWidth,
    );
  }

  static String buildWithFlags({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
    String label = '',
    required bool showKasir,
    required bool showKeterangan,
    required String footer,
    required String outletName,
    required String outletAddress,
    required String kontakOutlet,
    double? paperWidth,
    bool usePrintMarkers = true,
  }) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'id');
    final divider = _dividerFor(paperWidth);
    final infoLabelWidth = 11;
    final padChar = ' ';
    // Right-justified columns via _justifyBetween drift out of alignment in
    // WhatsApp's monospace (```) rendering once the gap gets wide (confirmed:
    // the price section's ~15-18 char gaps misalign while the item-detail
    // lines' shorter ~7-10 char gaps look fine). The small fixed-width
    // "label : value" pattern (_pad, same as the Kasir/Tgl Masuk info lines)
    // doesn't have that problem, so use it for the WhatsApp price section.
    final bool isWhatsApp = paperWidth == null;
    String priceLine(String label, String value) {
      if (isWhatsApp) {
        return '${_pad(label, width: infoLabelWidth)}: $value';
      }
      return _fixedPriceLine(label, value, width: _priceWidth(paperWidth));
    }

    String infoLine(String label, String value) => isWhatsApp
        ? '${_pad(label, width: infoLabelWidth)}: $value'
        : '${_pad(label, width: infoLabelWidth)} $value';

    final trxCode =
        snapshot['tr_id']?.toString() ??
        snapshot['tr_code']?.toString() ??
        snapshot['transaction_code']?.toString() ??
        '-';

    final kasir = snapshot['tr_userupdate'] ?? snapshot['kasir_name'] ?? '-';

    final customerName =
        customer?.name ??
        snapshot['customer_name'] ??
        snapshot['pelanggan'] ??
        '-';

    final catatan =
        snapshot['catatan']?.toString() ?? snapshot['notes']?.toString() ?? '';

    final grandTotal = _toDouble(
      snapshot['tr_total'] ??
          snapshot['grand_total'] ??
          snapshot['total_akhir'],
    );

    final nominalDP = _toDouble(
      snapshot['tr_dp'] ?? snapshot['dp_amount'] ?? snapshot['nominal_dp'],
    );

    final discount = _toDouble(
      snapshot['tr_diskon'] ??
          snapshot['discount_amount'] ??
          snapshot['potongan_diskon'],
    );

    final jemputAlamat = snapshot['jemput_alamat']?.toString() ?? '';
    final antarAlamat = snapshot['antar_alamat']?.toString() ?? '';
    final jemputBiaya = _toDouble(snapshot['jemput_biaya']);
    final antarBiaya = _toDouble(snapshot['antar_biaya']);
    final totalJemputAntar = jemputBiaya + antarBiaya;

    final rawTotalKotor = _toDouble(
      snapshot['total_kotor'] ??
          snapshot['subtotal_kotor'] ??
          snapshot['tr_total_kotor'],
    );

    final details = snapshot['details'] as List?;

    final depositPayment = _depositPayment(snapshot);
    final isDepositRupiah = depositPayment.id == 'DEPOSIT_RUPIAH';
    final isDepositKg = depositPayment.id == 'DEPOSIT_KG';
    final depositUsage = depositPayment.usage > 0
        ? depositPayment.usage
        : isDepositKg
        ? (details ?? const []).fold<double>(
            0,
            (sum, detail) =>
                sum +
                ((detail is Map &&
                        (detail['dtr_satuan'] ?? detail['satuan'] ?? '')
                                .toString()
                                .trim()
                                .toLowerCase() ==
                            'kg')
                    ? _toDouble(detail['dtr_qty'] ?? detail['qty'])
                    : 0),
          )
        : isDepositRupiah
        ? grandTotal
        : 0;

    final totalOrder = () {
      if (details != null && details.isNotEmpty) {
        final fromDetails = details.fold<double>(
          0.0,
          (sum, d) => sum + _toDouble(d['dtr_subtotal'] ?? d['subtotal']),
        );
        if (fromDetails > 0) return fromDetails;
      }

      final directSubtotal =
          snapshot['tr_subtotal'] ??
          snapshot['subtotal'] ??
          snapshot['total_order'];
      if (directSubtotal != null) {
        final val = _toDouble(directSubtotal);
        if (val > 0) return val;
      }

      if (rawTotalKotor > 0) {
        final val = rawTotalKotor - totalJemputAntar;
        if (val >= 0) return val;
      }

      final roundingAmt = _toDouble(
        snapshot['rounding_amount'] ?? snapshot['tr_rounding'] ?? 0,
      );
      return (grandTotal + discount - totalJemputAntar - roundingAmt).clamp(
        0.0,
        double.infinity,
      );
    }();

    final sisaBayar = _toDouble(
      snapshot['tr_sisa'] ??
          snapshot['sisa_bayar'] ??
          (nominalDP > 0 ? grandTotal - nominalDP : 0.0),
    );

    final cashAmount = _toDouble(
      snapshot['tr_cash'] ?? snapshot['cash_received'] ?? snapshot['cash'],
    );

    final roundingAmount = _toDouble(
      snapshot['rounding_amount'] ?? snapshot['tr_rounding'] ?? 0,
    );

    final paymentStatusText =
        snapshot['tr_status_pembayaran']?.toString() ??
        snapshot['payment_status']?.toString() ??
        snapshot['status_pembayaran']?.toString() ??
        '-';

    final paymentStatus = paymentStatusText.toLowerCase();

    final rawOrderStatus =
        snapshot['tr_status']?.toString() ??
        snapshot['tr_status_order']?.toString() ??
        snapshot['status_order']?.toString() ??
        snapshot['status']?.toString() ??
        snapshot['order_status']?.toString() ??
        snapshot['status_pesanan']?.toString() ??
        '';

    final orderStatusText = rawOrderStatus;
    final orderStatus = orderStatusText.toLowerCase().trim();

    final parfumNama = () {
      final direct = snapshot['parfum_nama']?.toString() ?? '';
      if (direct.isNotEmpty && direct != '-') return direct;

      final parfumObj = snapshot['parfum'];
      if (parfumObj is Map) {
        // API detail transaksi mengembalikan key ber-capital ("Nama"), tapi
        // sumber snapshot lain (mis. hasil checkout) pakai "nama"/"name"
        // lowercase. Cek semua variannya.
        final name =
            (parfumObj['nama'] ??
                    parfumObj['Nama'] ??
                    parfumObj['name'] ??
                    parfumObj['Name'] ??
                    '')
                .toString();
        if (name.isNotEmpty && name != '-') return name;
      }

      final alt = snapshot['nama_parfum']?.toString() ?? '';
      if (alt.isNotEmpty && alt != '-') return alt;

      return '';
    }();

    final isLunas = paymentStatus == 'lunas';
    final isBelumLunasWithoutDP = !isLunas && nominalDP <= 0;
    final isDPBelumLunas = !isLunas && nominalDP > 0;

    final isSelesai =
        orderStatus == 'selesai' ||
        orderStatus == 'siap ambil' ||
        orderStatus == 'siap diambil' ||
        orderStatus == 'completed' ||
        orderStatus == 'done' ||
        orderStatus == 'finish' ||
        orderStatus == 'finished';

    DateTime createdAt;

    try {
      final raw = snapshot['tr_created'] ?? snapshot['created_at'];

      if (raw is DateTime) {
        createdAt = raw;
      } else if (raw != null) {
        createdAt = DateTime.parse(raw.toString());
      } else {
        createdAt = DateTime.now();
      }
    } catch (_) {
      createdAt = DateTime.now();
    }

    final entryDate = dateFormat.format(createdAt);

    String estDate = '-';

    if (details != null && details.isNotEmpty) {
      final readyAt =
          details.first['ready_at'] ?? details.first['dtr_ready_at'];

      if (readyAt != null) {
        try {
          final dt = readyAt is DateTime
              ? readyAt
              : DateTime.parse(readyAt.toString());
          estDate = dateFormat.format(dt);
        } catch (_) {
          estDate = '-';
        }
      }
    }

    final orderDetail = _formatOrderDetail(
      details,
      showDuration: nota?.cnSettDurasi ?? true,
      lineWidth: _lineWidth(paperWidth),
      padChar: padChar,
    );
    final optionalItemDetail = _formatOptionalItems(
      nota?.cnSettItemCuci == true ? snapshot['optional_items'] : null,
      lineWidth: _lineWidth(paperWidth),
      padChar: padChar,
    );
    final optionalItemSection = optionalItemDetail.isNotEmpty
        ? '\n$divider\n$optionalItemDetail'
        : '';

    final StringBuffer price = StringBuffer();

    price.writeln(
      priceLine('SubTotal', CurrencyFormatter.formatToRupiah(totalOrder)),
    );

    if (jemputBiaya > 0) {
      price.writeln(
        priceLine('Jemput', CurrencyFormatter.formatToRupiah(jemputBiaya)),
      );
    }

    if (antarBiaya > 0) {
      price.writeln(
        priceLine('Antar', CurrencyFormatter.formatToRupiah(antarBiaya)),
      );
    }

    if (jemputBiaya > 0 && antarBiaya > 0) {
      price.writeln(
        priceLine(
          'Tot.J+A',
          CurrencyFormatter.formatToRupiah(totalJemputAntar),
        ),
      );
    }

    if (discount > 0) {
      price.writeln(
        priceLine('Diskon', '-Rp ${_rupiahWithoutPrefix(discount)}'),
      );
    }

    if (roundingAmount != 0 && (nota?.cnSettRounding ?? true)) {
      final sign = roundingAmount > 0 ? '+' : '-';
      price.writeln(
        priceLine(
          'Bulat',
          '$sign Rp ${_rupiahWithoutPrefix(roundingAmount.abs())}',
        ),
      );
    }

    if (isLunas && cashAmount > 0) {
      price.writeln(
        priceLine('Cash', CurrencyFormatter.formatToRupiah(cashAmount)),
      );
    }

    price.writeln(
      priceLine('Total', CurrencyFormatter.formatToRupiah(grandTotal)),
    );

    if (isDepositRupiah || isDepositKg) {
      price.writeln(
        priceLine('Metode', isDepositKg ? 'Deposit Kg' : 'Deposit Rupiah'),
      );
      final usageText = isDepositKg
          ? '${NumberFormat.decimalPattern('id_ID').format(depositUsage)} Kg'
          : CurrencyFormatter.formatToRupiah(depositUsage);
      price.writeln(priceLine('Deposit', usageText));
    }

    if (isDPBelumLunas) {
      price.writeln(
        priceLine('DP Dibayar', CurrencyFormatter.formatToRupiah(nominalDP)),
      );
    }

    // Tanggal pelunasan (pembayaran terakhir) ditampilkan di samping LUNAS.
    final lunasDate = isLunas ? _lunasDateText(snapshot) : null;
    final statusBayarLabel = isLunas ? 'LUNAS' : 'BELUM LUNAS';
    final statusBanner = lunasDate == null
        ? statusBayarLabel
        : '$statusBayarLabel $lunasDate';
    final statusNote = isSelesai ? 'CUCIAN SUDAH SELESAI\nSIAP DIAMBIL' : '';

    // ── Header: outlet info + trxCode (tanpa Pelanggan di sini) ──
    final List<String> headerLines = [outletName];

    if (outletAddress.isNotEmpty) {
      headerLines.add(outletAddress);
    }

    if (kontakOutlet.isNotEmpty) {
      headerLines.add(kontakOutlet);
    }

    headerLines.add(trxCode);

    // Tanda salinan ("UNTUK MERCHANT" / "UNTUK CUSTOMER"), kosong kalau tidak diminta.
    final copyLabelSuffix = label.trim().isEmpty
        ? ''
        : '\n${infoLine('Struk', label.trim())}';

    final outletHeader = usePrintMarkers
        ? _centerBlock(headerLines.join('\n'), width: _lineWidth(paperWidth))
        : headerLines.join('\n');

    // ── Info section ──
    final StringBuffer info = StringBuffer();

    if (showKasir) {
      info.writeln(infoLine('Kasir', kasir));
    }

    info.writeln(infoLine('Tgl Masuk', entryDate));
    info.writeln(infoLine('Est Selesai', estDate));
    // Nomor WA pelanggan, sejajar dengan label info lain (kosong kalau tidak ada).
    final customerPhone =
        customer?.phone ??
        snapshot['customer_phone']?.toString() ??
        snapshot['no_hp']?.toString() ??
        '';
    if (customerPhone.trim().isNotEmpty) {
      info.writeln(infoLine('No WA', customerPhone.trim()));
    }

    if (parfumNama.isNotEmpty) {
      info.writeln(infoLine('Parfum', parfumNama));
    }

    if (jemputAlamat.isNotEmpty) {
      info.writeln(
        _wrapAddress('Jemput', jemputAlamat, lineWidth: _lineWidth(paperWidth)),
      );
    }

    if (antarAlamat.isNotEmpty) {
      info.writeln(
        _wrapAddress('Antar', antarAlamat, lineWidth: _lineWidth(paperWidth)),
      );
    }

    if (showKeterangan && catatan.isNotEmpty) {
      info.writeln(infoLine('Catatan', catatan));
    }

    // Catatan "CUCIAN SUDAH SELESAI / SIAP DIAMBIL" (kalau pesanan selesai),
    // di-center per baris.
    final selesaiLines = statusNote.isNotEmpty
        ? (usePrintMarkers
              ? statusNote
                    .split('\n')
                    .map((line) => _center(line, width: _lineWidth(paperWidth)))
                    .toList()
              : statusNote.split('\n'))
        : <String>[];

    final remainingAmount = CurrencyFormatter.formatToRupiah(
      isDPBelumLunas ? sisaBayar : grandTotal,
    );
    final remainingPaymentLine = isDPBelumLunas
        ? 'Kurang: $remainingAmount'
        : remainingAmount;
    final hasNominalBelumLunas = isDPBelumLunas || isBelumLunasWithoutDP;

    final customerLine = usePrintMarkers
        ? '~~CUST~~$customerName'
        : customerName;

    // Blok status dengan hierarki yang benar:
    //   BELUM LUNAS            (banner besar)
    //   Rp21.500               (nominal, TEPAT di bawah banner)
    //   CUCIAN SUDAH SELESAI   (catatan status, kalau pesanan selesai)
    //   SIAP DIAMBIL
    //   ----------------       (divider penutup, kalau ada nominal)
    // Sebelumnya nominal keliru diletakkan setelah "SIAP DIAMBIL" sehingga
    // urutannya terbaca acak (banner, catatan, baru nominal di bawah).
    final statusBlock = [
      usePrintMarkers ? '~~STATUS~~$statusBanner' : statusBanner,
      if (hasNominalBelumLunas)
        usePrintMarkers ? '~~$remainingPaymentLine' : remainingPaymentLine,
      ...selesaiLines,
      if (hasNominalBelumLunas) divider,
    ].join('\n');

    // Footer (mis. "Harap membawa bon ini ketika mengambil pakaian") datang
    // sebagai satu baris panjang. Baris lain sudah di-word-wrap sebelum
    // dicetak (_wrapTextByWords); footer tidak, jadi printer/byte-encoder
    // memotongnya berdasarkan jumlah karakter mentah dan bisa memutus
    // tengah kata. Bungkus per-kata di sini juga, khusus untuk cetak fisik.
    final wrappedFooter = usePrintMarkers && footer.isNotEmpty
        ? _wrapFooterLines(footer, width: _lineWidth(paperWidth)).join('\n')
        : footer;

    // Tanda salinan diletakkan tepat di bawah baris info terakhir (Parfum dst).
    final infoBlock = '${info.toString().trimRight()}$copyLabelSuffix';
    // Padding spasi hanya dapat sejajar secara konsisten jika WhatsApp
    // merender blok ini dengan font monospace. Fence tidak dipakai pada nota
    // cetak, sehingga keluaran printer fisik tetap sama seperti sebelumnya.
    final formattedInfo = isWhatsApp ? '```\n$infoBlock\n```' : infoBlock;

    final rawText =
        '''$outletHeader
$divider
$customerLine
$divider
$formattedInfo
$divider
$orderDetail$optionalItemSection
$divider
${price.toString().trimRight()}
$divider
$statusBlock
$wrappedFooter''';

    if (!usePrintMarkers) return rawText;

    // Printer men-center-align setiap baris secara independen (supaya blok
    // teks jatuh di tengah kertas fisik, bukan nempel kiri — lihat
    // permission_provider.dart). Itu cuma menghasilkan kolom yang rapi kalau
    // SEMUA baris punya panjang yang sama persis; kalau tidak, tiap baris
    // bergeser beda-beda seolah "indent acak" (mis. baris "Kasir"/"Parfum"
    // yang variatif panjangnya, atau nama layanan tambahan yang lebih
    // pendek dari baris qty/harga di bawahnya). Baris header/divider/marker
    // (~~...) sudah punya penanganan lebar/alignment sendiri, sisanya kita
    // pad rata kanan ke lebar tetap di sini.
    final width = _lineWidth(paperWidth);
    final paddedLines = rawText.split('\n').map((line) {
      if (line.startsWith('~~') ||
          line.startsWith('---') ||
          line.startsWith('===') ||
          line.length >= width) {
        return line;
      }
      return line.padRight(width);
    });

    return paddedLines.join('\n');
  }

  static String getLinkNota(Map snapshot) {
    final String webBaseUrl = "${ApiClient.plainUrl}/nota/";

    // Token bertanda tangan dari server: nota lengkap.
    final signedToken = snapshot['nota_token']?.toString() ?? '';
    if (signedToken.isNotEmpty) return "$webBaseUrl$signedToken";

    // Tanpa token: link lama (hanya ringkasan di server).

    final trxCode =
        snapshot['tr_id']?.toString() ??
        snapshot['tr_code']?.toString() ??
        snapshot['transaction_code']?.toString() ??
        '-';

    final encodedId = base64Url
        .encode(utf8.encode(trxCode))
        .replaceAll('=', '');

    return "$webBaseUrl$encodedId";
  }

  static String _resolveFooter(NotaSettings? nota) {
    final showCustom = nota?.cnSettNota ?? false;
    final customText = nota?.cnFooterNota ?? '';

    return (showCustom && customText.isNotEmpty) ? customText : '';
  }

  static String _center(String text, {int width = 32}) {
    if (text.length >= width) return text;

    final total = width - text.length;
    final left = total ~/ 2;
    final right = total - left;

    return ' ' * left + text + ' ' * right;
  }

  static String _formatOrderDetail(
    List? details, {
    required bool showDuration,
    required int lineWidth,
    String padChar = ' ',
  }) {
    if (details == null || details.isEmpty) {
      return 'Tidak ada detail';
    }

    return details
        .map((d) {
          String name = d['nama_layanan']?.toString() ?? '';

          if (name.isEmpty) {
            final dtrNama = d['dtr_nama_layanan']?.toString() ?? '';
            final parenRegex = RegExp(r'^.*?\(\s*(.*?)\s*\)$');
            final match = parenRegex.firstMatch(dtrNama);
            name = match != null ? match.group(1)! : dtrNama;
          }

          if (name.isEmpty) {
            name =
                d['nama_kategori']?.toString() ??
                d['dtr_nama_kategori']?.toString() ??
                '-';
          }

          final qty = d['dtr_qty'] ?? d['qty'] ?? 0;
          final qtyDouble = _toDouble(qty);
          final satuan = d['dtr_satuan'] ?? d['satuan'] ?? '';
          final subtotal = _toDouble(d['dtr_subtotal'] ?? d['subtotal']);
          final unitPrice = qtyDouble == 0 ? 0.0 : subtotal / qtyDouble;

          final qtyStr = qtyDouble % 1 == 0
              ? qtyDouble.toInt().toString()
              : qtyDouble
                    .toStringAsFixed(4)
                    .replaceAll(RegExp(r'0+$'), '')
                    .replaceAll(RegExp(r'\.$'), '');

          final durasi = d['duration'] ?? d['durasi'] ?? d['dtr_durasi'];
          final durasiSatuan =
              d['duration_unit'] ??
              d['durasi_satuan'] ??
              d['dtr_durasi_satuan'] ??
              '';
          final durasiStr =
              (showDuration &&
                  durasi != null &&
                  durasi.toString().isNotEmpty &&
                  durasi.toString() != '0')
              ? ' ($durasi $durasiSatuan)'
              : '';

          final left =
              '$qtyStr $satuan x ${CurrencyFormatter.formatToRupiah(unitPrice)}';
          final right = CurrencyFormatter.formatToRupiah(subtotal);
          final wrapWidth = lineWidth;
          final nameLines = _wrapTextByWords(
            '$name$durasiStr',
            width: wrapWidth,
          );
          final safeNameBlock = nameLines.isEmpty ? '-' : nameLines.join('\n');
          // Estimasi selesai per layanan (cuci 1 hari vs 2 hari beda tanggal).
          final readyRaw = d['ready_at'] ?? d['dtr_ready_at'];
          String est = '';
          if (readyRaw != null) {
            try {
              final dt = readyRaw is DateTime
                  ? readyRaw
                  : DateTime.parse(readyRaw.toString());
              est = DateFormat('dd/MM/yyyy HH:mm', 'id').format(dt);
            } catch (_) {
              est = '';
            }
          }
          final estLine = est.isEmpty ? '' : '\n${_pad('Est Selesai')} $est';
          return '$safeNameBlock\n${_justifyBetween(left, right, width: wrapWidth, minGap: 2, padChar: padChar)}$estLine';
        })
        // Baris kosong antar layanan supaya tiap item (nama + qty/harga)
        // terbaca sebagai satu grup, tidak menempel ke layanan berikutnya.
        .join('\n\n');
  }

  static String _formatOptionalItems(
    dynamic rawItems, {
    required int lineWidth,
    String padChar = ' ',
  }) {
    if (rawItems is! List || rawItems.isEmpty) return '';

    final grouped = <String, List<Map>>{};
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final serviceName = raw['service_name']?.toString().trim() ?? '';
      grouped.putIfAbsent(serviceName, () => []).add(raw);
    }

    if (grouped.isEmpty) return '';

    final lines = <String>[];
    grouped.forEach((serviceName, items) {
      if (serviceName.isNotEmpty) {
        final wrapWidth = lineWidth;
        lines.addAll(_wrapTextByWords(serviceName, width: wrapWidth));
      }
      for (final item in items) {
        final itemName =
            (item['name'] ??
                    item['item_name'] ??
                    item['nama_item'] ??
                    item['item_id'] ??
                    '-')
                .toString()
                .trim();
        final qty = item['qty'] ?? 1;
        final keterangan = item['keterangan']?.toString().trim() ?? '';
        final note = keterangan.isNotEmpty ? ' ($keterangan)' : '';
        final rightText = '$qty pcs';
        final leftWidth = lineWidth - rightText.length - 1;
        final leftLines = _wrapTextByWords(
          '$itemName$note',
          width: leftWidth > 4 ? leftWidth : lineWidth,
        );
        for (var i = 0; i < leftLines.length; i++) {
          lines.add(
            i == 0
                ? _justifyBetween(
                    leftLines[i],
                    rightText,
                    width: lineWidth,
                    padChar: padChar,
                  )
                : leftLines[i],
          );
        }
      }
    });

    return lines.join('\n');
  }
}
