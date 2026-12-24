import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/diskon_model.dart';
import 'package:piposmart_pro/data/models/setting_nota_model.dart';
import 'package:piposmart_pro/data/models/transaction_model.dart';
import 'package:piposmart_pro/providers/notaprint_provider.dart';
import 'package:piposmart_pro/providers/permission_provider.dart';
import 'package:piposmart_pro/screens/home/home_screen.dart';
import 'package:piposmart_pro/screens/settings/printer/kelolah_permission.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/shared/widgets/send_nota_image.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class OrderSuccessModal extends StatefulWidget {
  final BuildContext parentContext;
  final Customer? customer;
  final Map<String, dynamic> snapshot;
  final NotaSettings? nota;
  final String customerId;
  final String customerName;
  final String orderDetail;
  final String perfume;
  final String entryDate;
  final String estimatedDate;
  final String paymentStatus;
  final String paymentMethod;
  final double totalOrder;
  final double nominalDP;
  final double discount;
  final double total;
  final double sisaBayar;
  final bool fromDetail;
  final double jemputBiaya;
  final double antarBiaya;
  final double roundingAmount;

  const OrderSuccessModal({
    super.key,
    required this.parentContext,
    required this.snapshot,
    this.nota,
    this.customer,
    required this.customerId,
    required this.customerName,
    required this.orderDetail,
    required this.perfume,
    required this.entryDate,
    required this.estimatedDate,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.totalOrder,
    required this.nominalDP,
    required this.discount,
    required this.total,
    required this.sisaBayar,
    this.fromDetail = false,
    this.jemputBiaya = 0.0,
    this.antarBiaya = 0.0,
    this.roundingAmount = 0.0,
  });

  @override
  State<OrderSuccessModal> createState() => _OrderSuccessModalState();
}

class _OrderSuccessModalState extends State<OrderSuccessModal> {
  late final AudioPlayer _audioPlayer;

  Diskon? get _selectedDiscount {
    final raw = widget.snapshot['diskon'];
    if (raw is Diskon) return raw;
    if (raw is Map<String, dynamic>) return Diskon.fromJson(raw);
    return null;
  }

  String get _discountLabel {
    final selectedDiscount = _selectedDiscount;
    if (selectedDiscount != null) return selectedDiscount.paymentLabel;
    final rawLabel = widget.snapshot['discount_label']?.toString().trim();
    if (rawLabel != null && rawLabel.isNotEmpty) return rawLabel;
    return 'Diskon';
  }

  bool get _isLunas => widget.paymentStatus.toLowerCase() == 'lunas';
  bool get _isBelumLunasWithoutDP => !_isLunas && widget.nominalDP <= 0;
  bool get _isDPBelumLunas => !_isLunas && widget.nominalDP > 0;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    if (!widget.fromDetail) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleMainFlow();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _playSuccessSound();
    });
  }

  // ─── FLOW UTAMA ─────────────────────────────────────────────────────────────
  //
  // Printer TIDAK terhubung:
  //   → Dialog: "Apakah ingin mengirim struk?" → Ya = buka WA | Tidak = selesai
  //
  // Printer TERHUBUNG:
  //   1. Dialog: "Cetak nota?" → Ya/Lewati
  //   2. Dialog: "Apakah ingin mengirim struk?" → Ya = buka WA | Tidak = selesai
  // ────────────────────────────────────────────────────────────────────────────

  Future<void> _handleMainFlow() async {
    if (!mounted) return;

    final permProvider = context.read<PermissionProvider>();
    final isConnected = await permProvider.refreshConnectionStatus();
    if (!mounted) return;

    if (!isConnected) {
      // Print hanya dijalankan kalau printer benar-benar terhubung.
      // Kalau belum connected, langsung lanjut ke flow WhatsApp.
      await _askSendWhatsApp();
    } else {
      // ── Printer terhubung: flow cetak dulu, lalu tanya WA ──

      // Pastikan Bluetooth nyala
      final isBluetoothOn = await permProvider.checkBluetoothState();
      if (!mounted) return;

      if (!isBluetoothOn) {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PermissionPage()));
        if (!mounted) return;

        final isNowOn = await permProvider.checkBluetoothState();
        if (!mounted) return;
        if (!isNowOn) {
          // Bluetooth tetap mati setelah dari halaman izin, tanya WA saja
          await _askSendWhatsApp();
          return;
        }
      }

      final cetakNota = await _showConfirmDialog(
        'Apakah Anda ingin mencetak nota?',
      );
      if (!mounted) return;
      if (cetakNota == true) {
        await _printStruk();
        if (!mounted) return;
      }

      // Step 2 – Tanya kirim WA
      await _askSendWhatsApp();
    }

    if (mounted) setState(() {});
  }

  Future<void> _playSuccessSound() async {
    try {
      await _audioPlayer.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {},
          ),
          android: AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
      await _audioPlayer.setReleaseMode(ReleaseMode.stop);
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.play(AssetSource('sounds/success_soft_01.m4a'));
    } catch (e) {
      debugPrint('🔇 Order success sound playback failed: $e');
    }
  }

  // ─── DIALOG KONFIRMASI GENERIK ───────────────────────────────────────────

  Future<bool?> _showConfirmDialog(String message) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ConfirmDialog(message: message),
    );
  }

  // ─── TANYA KIRIM WA ──────────────────────────────────────────────────────

  Future<void> _askSendWhatsApp() async {
    if (!mounted) return;

    final kirimWa = await _showConfirmDialog(
      'Apakah Anda ingin mengirim struk ke WhatsApp customer?',
    );
    if (!mounted) return;

    if (kirimWa == true) {
      final isBusiness = await _pilihAkunWa();
      if (isBusiness == null || !mounted) return;
      await _sendWhatsApp(isBusiness: isBusiness);
    }
  }

  /// Pilih WhatsApp biasa atau WhatsApp Business. Opsi yang tidak terpasang
  /// ditandai dan tidak bisa dipilih. Mengembalikan null jika dibatalkan.
  Future<bool?> _pilihAkunWa() async {
    final provider = context.read<NotaPrintProvider>();
    final installed = await provider.checkInstalledWaApps();
    if (!mounted) return null;

    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        Widget tile({
          required String title,
          required String subtitle,
          required bool available,
          required bool isBusiness,
        }) {
          final brandColor = available ? const Color(0xFF25D366) : Colors.grey;
          // Logo asli WhatsApp (sama dengan di Pusat Bantuan). Versi Business
          // diberi lencana toko kecil di pojok kanan bawah.
          final logo = FaIcon(
            FontAwesomeIcons.whatsapp,
            color: brandColor,
            size: 30,
          );
          final enabled = available;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                if (available) {
                  Navigator.pop(ctx, isBusiness);
                  return;
                }
                // Tutup pilihan dulu agar toast tampil di atas layar utama.
                Navigator.pop(ctx);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  CustomToast.show(
                    context,
                    message: isBusiness
                        ? 'WhatsApp Business tidak ada'
                        : 'WhatsApp tidak ada',
                    isError: true,
                  );
                });
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF0F2F5)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0D101828),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: enabled
                            ? const Color(0xFFEFFAF3)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: isBusiness
                            ? Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned.fill(child: Center(child: logo)),
                                  Positioned(
                                    right: -4,
                                    bottom: -4,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: brandColor,
                                          width: 1,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.storefront_rounded,
                                        size: 10,
                                        color: brandColor,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Center(child: logo),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: AppFont.w700,
                              color: Color(0xFF1F2937),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            enabled
                                ? subtitle
                                : 'Tidak terpasang di perangkat ini',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF7B8794),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: enabled ? AppPalette.primary : Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Kirim lewat aplikasi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih akun WhatsApp untuk mengirim nota ke pelanggan',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF7B8794)),
                ),
                const SizedBox(height: 14),
                tile(
                  title: 'WhatsApp',
                  subtitle: 'Akun WhatsApp biasa',
                  available: installed.hasPersonal,
                  isBusiness: false,
                ),
                const SizedBox(height: 12),
                tile(
                  title: 'WhatsApp Business',
                  subtitle: 'Akun bisnis',
                  available: installed.hasBusiness,
                  isBusiness: true,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── KIRIM VIA WHATSAPP ──────────────────────────────────────────────────

  Future<void> _sendWhatsApp({bool isBusiness = false}) async {
    await SendNotaImage.share(
      context: context,
      snapshot: widget.snapshot,
      customer: widget.customer,
      nota: widget.nota,
      isBusiness: isBusiness,
      directToWhatsApp: true,
    );
  }

  // ─── CETAK STRUK ─────────────────────────────────────────────────────────

  Future<void> _printStruk() async {
    final permProvider = context.read<PermissionProvider>();

    final isConnected = await permProvider.refreshConnectionStatus();
    if (!mounted) return;

    if (!isConnected) {
      CustomToast.show(
        context,
        message: 'Printer belum terhubung. Sambungkan printer terlebih dahulu.',
        isError: true,
      );
      return;
    }

    final printProvider = context.read<NotaPrintProvider>();
    await printProvider.printMerchantOnly(
      context: context,
      snapshot: widget.snapshot,
      customer: widget.customer,
    );

    if (!mounted) return;

    final error = printProvider.lastError;
    if (error != null) {
      CustomToast.show(context, message: error, isError: true);
      printProvider.clearError();
    }
  }

  void _backToHome() {
    if (widget.fromDetail) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: widget.fromDetail,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _backToHome();
      },
      child: AppScaffold(
        backgroundColor: const Color(0xFFF7F8FA),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF7F8FA),
          elevation: 0,
          leading: IconButton(
            onPressed: _backToHome,
            icon: const Icon(Icons.close_rounded, color: Color(0xFF1F2937)),
          ),
          title: const Text(
            'Pesanan Berhasil',
            style: TextStyle(
              fontSize: 18,
              fontWeight: AppFont.w800,
              color: Color(0xFF111827),
            ),
          ),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 132),
          child: Column(
            children: [
              _buildSuccessBanner(),
              const SizedBox(height: 14),
              _buildPriceSummaryCard(),
              const SizedBox(height: 14),
              _buildInfoCard(),
            ],
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          width: double.infinity,
          height: 56,
          child: FloatingActionButton.extended(
            onPressed: _backToHome,
            elevation: 4,
            backgroundColor: AppPalette.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            label: const Text(
              'Kembali ke Beranda',
              style: TextStyle(fontSize: 14, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 32),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppPalette.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 40,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Berhasil Membuat Pesanan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: AppFont.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pesanan tersimpan dan siap diproses',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE9EDF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D172033),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _sectionLabel('DETAIL PESANAN'),
          _buildDetailRow(
            'Nama Customer',
            '#${widget.customerId.padLeft(3, '0')} | ${widget.customerName}',
            wrapValue: true,
          ),
          _buildOrderItems(),
          _buildWashedItems(),
          if (widget.perfume.trim().isNotEmpty && widget.perfume.trim() != '-')
            _buildDetailRow('Parfume', widget.perfume),
          if (_snapshotText('rak_nama').isNotEmpty)
            _buildDetailRow('Rak', _snapshotText('rak_nama')),
          if (_snapshotText('jemput_alamat').isNotEmpty)
            _buildDetailRow(
              'Jemput',
              _snapshotText('jemput_alamat'),
              wrapValue: true,
            ),
          if (_snapshotText('antar_alamat').isNotEmpty)
            _buildDetailRow(
              'Antar',
              _snapshotText('antar_alamat'),
              wrapValue: true,
            ),
          if (_snapshotText('notes').isNotEmpty)
            _buildDetailRow('Catatan', _snapshotText('notes'), wrapValue: true),
          _buildDetailRow('Tgl Masuk', widget.entryDate),
          _buildDetailRow('Est Selesai', widget.estimatedDate),
          _buildDetailRow(
            'Status Pembayaran',
            widget.paymentStatus,
            valueColor: widget.paymentStatus.contains('Belum Lunas')
                ? const Color(0xFFE53935)
                : const Color(0xFF16A568),
          ),
          if (!_isBelumLunasWithoutDP)
            _buildDetailRow('Metode Pembayaran', widget.paymentMethod),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: AppFont.w800,
          letterSpacing: 1.1,
          color: Color(0xFF9AA4B2),
        ),
      ),
    ),
  );

  Widget _buildPriceSummaryCard() {
    return PhysicalShape(
      clipper: const _ReceiptEdgeClipper(),
      color: Colors.white,
      shadowColor: const Color(0x33172033),
      elevation: 6,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 30),
        child: Column(
          children: [
            _sectionLabel('RINGKASAN PEMBAYARAN'),
            _buildPriceRow('Total Pesanan', widget.totalOrder),
            if (widget.jemputBiaya > 0) ...[
              const SizedBox(height: 10),
              _buildPriceRow('Biaya Jemput', widget.jemputBiaya),
            ],
            if (widget.antarBiaya > 0) ...[
              const SizedBox(height: 10),
              _buildPriceRow('Biaya Antar', widget.antarBiaya),
            ],
            if (widget.discount > 0) ...[
              const SizedBox(height: 10),
              _buildPriceRow(_discountLabel, widget.discount, isDiscount: true),
            ],
            if (widget.roundingAmount != 0) ...[
              const SizedBox(height: 10),
              _buildPriceRow(
                'Pembulatan',
                widget.roundingAmount,
                isRounding: true,
              ),
            ],
            const SizedBox(height: 14),
            const _DashedDivider(),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: AppPalette.ink,
                  ),
                ),
                Text(
                  CurrencyFormatter.formatToRupiah(widget.total),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: AppFont.w800,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
            if (_isDPBelumLunas) ...[
              const SizedBox(height: 14),
              const _DashedDivider(),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F3),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _buildPriceRow('Nominal DP', widget.nominalDP),
                    const SizedBox(height: 8),
                    _buildPriceRow(
                      'Sisa Bayar',
                      widget.sisaBayar,
                      isSisa: true,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    Color? valueColor,
    bool wrapValue = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 5,
            child: wrapValue
                ? Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13,
                      color: valueColor ?? Colors.black87,
                    ),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      value,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 13,
                        color: valueColor ?? Colors.black87,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailOrderRow(String label, String value) {
    final items = value.split('\n');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: items.map((item) {
              final parts = item.split(' | ');
              if (parts.length >= 2) {
                final qtyPrice = parts[0].trim();
                final serviceName = parts.sublist(1).join(' | ').trim();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        qtyPrice,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                        textAlign: TextAlign.right,
                        softWrap: true,
                      ),
                      Text(
                        serviceName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF666666),
                        ),
                        textAlign: TextAlign.right,
                        softWrap: true,
                      ),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  item.trim(),
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                  textAlign: TextAlign.right,
                  softWrap: true,
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderItems() {
    final rawItems = widget.snapshot['cart_items'];
    final items = rawItems is List
        ? rawItems.whereType<CartItem>().toList()
        : const <CartItem>[];

    if (items.isEmpty) {
      return _buildDetailOrderRow('Detail Order', widget.orderDetail);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 12),
            child: Text(
              'LAYANAN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w800,
                letterSpacing: 1.1,
                color: Color(0xFF9AA4B2),
              ),
            ),
          ),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.serviceName,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                        Text(
                          '(${item.duration} ${item.durationUnit})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF777777),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${_formatQty(item.qty)} ${item.unit} × ${CurrencyFormatter.formatToRupiah(item.price)}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _snapshotText(String key) =>
      (widget.snapshot[key] ??
              widget.snapshot[key == 'notes' ? 'catatan' : key] ??
              '')
          .toString()
          .trim();

  /// Item cuci (baju, celana, dst.) dikelompokkan per layanan, sama seperti
  /// teks WhatsApp.
  Widget _buildWashedItems() {
    final raw = widget.snapshot['optional_items'] ?? widget.snapshot['items'];
    final rows = (raw is List ? raw : const [])
        .whereType<Map>()
        .where((e) => (e['name'] ?? '').toString().trim().isNotEmpty)
        .toList();
    if (rows.isEmpty) return const SizedBox.shrink();

    final byService = <String, List<Map>>{};
    for (final w in rows) {
      final svc = (w['service_name'] ?? '').toString().trim();
      byService.putIfAbsent(svc, () => []).add(w);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6, bottom: 10),
            child: Text(
              'ITEM YANG DICUCI',
              style: TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w800,
                letterSpacing: 1.1,
                color: Color(0xFF9AA4B2),
              ),
            ),
          ),
          ...byService.entries.expand((entry) sync* {
            if (entry.key.isNotEmpty) {
              yield Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                    color: AppPalette.primary,
                  ),
                ),
              );
            }
            for (final w in entry.value) {
              final ket = (w['keterangan'] ?? '').toString().trim();
              yield Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '• ${w['name']}${ket.isNotEmpty ? ' ($ket)' : ''}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Text(
                      '${w['qty'] ?? 1} pcs',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              );
            }
          }),
        ],
      ),
    );
  }

  String _formatQty(double value) {
    return value % 1 == 0
        ? value.toInt().toString()
        : value.toString().replaceFirst(RegExp(r'0+$'), '');
  }

  Widget _buildPriceRow(
    String label,
    double amount, {
    bool isDiscount = false,
    bool isSisa = false,
    bool isRounding = false,
  }) {
    final formattedAmount = isDiscount && amount > 0
        ? CurrencyFormatter.formatToRupiah(amount).replaceAll('Rp ', '')
        : CurrencyFormatter.formatToRupiah(amount);

    final displayAmount = isRounding
        ? '${amount >= 0 ? '+' : '-'}${formattedAmount.replaceFirst('-', '').trim()}'
        : formattedAmount;

    final amountColor = isRounding
        ? const Color(0xFFCBD5E1)
        : isSisa
        ? AppPalette.primary
        : AppPalette.ink;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSisa ? AppFont.w700 : AppFont.w500,
              color: const Color(0xFF667085),
            ),
            softWrap: true,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 4,
          child: Text(
            displayAmount,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSisa ? AppFont.w800 : AppFont.w600,
              color: amountColor,
            ),
            softWrap: true,
          ),
        ),
      ],
    );
  }
}

/// Tepi atas & bawah bergerigi seperti struk.
class _ReceiptEdgeClipper extends CustomClipper<Path> {
  const _ReceiptEdgeClipper();

  static const double _tooth = 14;
  static const double _depth = 8;

  @override
  Path getClip(Size size) {
    final path = Path()..moveTo(0, _depth);
    double x = 0;
    while (x < size.width) {
      final next = (x + _tooth).clamp(0, size.width).toDouble();
      path.lineTo(x + _tooth / 2, 0);
      path.lineTo(next, _depth);
      x = next;
    }
    path.lineTo(size.width, size.height - _depth);
    x = size.width;
    while (x > 0) {
      final prev = (x - _tooth).clamp(0, size.width).toDouble();
      path.lineTo(x - _tooth / 2, size.height);
      path.lineTo(prev, size.height - _depth);
      x = prev;
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = (constraints.maxWidth / 8).floor();
          return Row(
            children: List.generate(
              count,
              (_) => const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 4,
                    height: 1,
                    child: ColoredBox(color: Color(0xFFD5DBE3)),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─── DIALOG KONFIRMASI (Ya / Tidak) ─────────────────────────────────────────

class _ConfirmDialog extends StatelessWidget {
  final String message;

  const _ConfirmDialog({required this.message});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Text(
        message,
        style: const TextStyle(fontSize: 13, color: Color(0xFF666666)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Tidak', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppPalette.primary,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text('Ya', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
