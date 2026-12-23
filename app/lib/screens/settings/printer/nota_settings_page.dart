import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:piposmart_pro/core/utils/logo_thermal.dart';

import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/setting_nota_model.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/setting_nota_provider.dart';
import 'package:piposmart_pro/screens/settings/printer/widgets/review_nota.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

part 'widgets/nota_logo_screens.dart';
part 'widgets/nota_settings_widgets.dart';

class NotaSettingsPage extends StatefulWidget {
  const NotaSettingsPage({super.key});

  @override
  State<NotaSettingsPage> createState() => _NotaSettingsPageState();
}

class _NotaSettingsPageState extends State<NotaSettingsPage> {
  final TextEditingController _footerNoteController = TextEditingController();
  final TextEditingController _whatsappNoteController = TextEditingController();

  bool _isFooterDirty = false;
  bool _isWhatsappDirty = false;
  String _syncedFooterNote = '';
  String _syncedWhatsappNote = '';

  static const Color primaryColor = AppPalette.primary;
  static const Color darkColor = Color(0xFF2C3E50);
  static const Color backgroundColor = Color(0xFFF8F9FA);

  // Template siap-pakai. User cukup tap salah satu untuk mengisi field, lalu
  // tetap bebas mengeditnya. Tambah/kurangi entri di sini bila perlu.
  static const List<String> _printFooterTemplates = [
    'Harap membawa bon ini ketika mengambil pakaian',
    'Barang tidak diambil >30 hari di luar tanggung jawab kami',
    'Komplain maksimal 1x24 jam setelah barang diterima',
    'Simpan nota ini sebagai bukti pengambilan',
  ];

  static const List<String> _whatsappFooterTemplates = [
    'Terima kasih telah menggunakan jasa kami 🙏',
    'Terima Kasih, Datang Lagi ya 😊',
    'Cucian bersih, pelanggan senang 🧺',
    'Kepuasan Anda prioritas kami ✨',
  ];

  bool get _hasDraftChanges => _isFooterDirty || _isWhatsappDirty;

  @override
  void initState() {
    super.initState();
    _footerNoteController.addListener(_handleFooterDraftChanged);
    _whatsappNoteController.addListener(_handleWhatsappDraftChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotaSettingsProvider>().fetchNotaSettings(force: true);
    });
  }

  @override
  void dispose() {
    _footerNoteController
      ..removeListener(_handleFooterDraftChanged)
      ..dispose();
    _whatsappNoteController
      ..removeListener(_handleWhatsappDraftChanged)
      ..dispose();
    super.dispose();
  }

  void _handleFooterDraftChanged() {
    final isDirty = _footerNoteController.text != _syncedFooterNote;
    if (_isFooterDirty == isDirty || !mounted) return;
    setState(() => _isFooterDirty = isDirty);
  }

  void _handleWhatsappDraftChanged() {
    final isDirty = _whatsappNoteController.text != _syncedWhatsappNote;
    if (_isWhatsappDirty == isDirty || !mounted) return;
    setState(() => _isWhatsappDirty = isDirty);
  }

  void _syncDraftFromSettings(NotaSettings? settings, {bool force = false}) {
    if (settings == null) return;

    if (force || !_isFooterDirty) {
      _syncedFooterNote = settings.cnFooterNota;
      _setControllerText(_footerNoteController, settings.cnFooterNota);
    }

    if (force || !_isWhatsappDirty) {
      _syncedWhatsappNote = settings.cnFooterWhatsapp;
      _setControllerText(_whatsappNoteController, settings.cnFooterWhatsapp);
    }
  }

  void _setControllerText(TextEditingController controller, String value) {
    if (controller.text == value) return;
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  String _pickValue(String primary, String fallback) {
    final candidate = primary.trim();
    if (candidate.isNotEmpty) return candidate;
    return fallback.trim();
  }

  bool _hasProfileMismatch({
    required NotaSettings? settings,
    required AppProvider appProvider,
  }) {
    final outlet = appProvider.outlet;
    if (outlet == null) return false;

    final expectedName = outlet.nama.trim();
    final expectedAddress = (outlet.alamat ?? '').trim();
    final expectedPhone = (outlet.noHp ?? '').trim();

    if (settings == null) {
      return expectedName.isNotEmpty ||
          expectedAddress.isNotEmpty ||
          expectedPhone.isNotEmpty;
    }

    return settings.cnNamaOutlet.trim() != expectedName ||
        settings.cnAlamat.trim() != expectedAddress ||
        settings.cnKontak.trim() != expectedPhone;
  }

  Future<void> _saveFooterSettings() async {
    final provider = context.read<NotaSettingsProvider>();
    if (provider.notaSettings == null) {
      await provider.fetchNotaSettings(force: true);
      if (!mounted) return;
    }

    if (provider.notaSettings == null) {
      _showToast('Pengaturan nota belum siap. Coba muat ulang halaman.', false);
      return;
    }

    final result = await provider.updateNotaSettings({
      'cn_footer_nota': _footerNoteController.text.trim(),
      'cn_footer_whatsapp': _whatsappNoteController.text.trim(),
    });

    if (!mounted) return;

    if (result['success'] == true) {
      _syncDraftFromSettings(provider.notaSettings, force: true);
    }

    _showToast(
      result['message'] ?? 'Pengaturan nota berhasil disimpan',
      result['success'] == true,
    );
  }

  Future<void> _handleToggleChange(String fieldName, bool value) async {
    final result = await context.read<NotaSettingsProvider>().toggleField(
      fieldName,
      value,
    );

    if (!mounted) return;

    _showToast(
      result['message'] ??
          (result['success'] == true
              ? 'Pengaturan tampilan berhasil diperbarui'
              : 'Gagal menyimpan perubahan'),
      result['success'] == true,
    );
  }

  Future<void> _handlePrinterSizeChange(int value) async {
    final result = await context.read<NotaSettingsProvider>().updatePrinterSize(
      value,
    );

    if (!mounted) return;

    _showToast(
      result['message'] ??
          (result['success'] == true
              ? 'Ukuran printer berhasil diperbarui'
              : 'Gagal memperbarui ukuran printer'),
      result['success'] == true,
    );
  }

  Future<void> _syncProfileFromOutlet() async {
    final appProvider = context.read<AppProvider>();
    final outlet = appProvider.outlet;

    if (outlet == null) {
      _showToast('Profil outlet belum tersedia. Coba muat ulang data.', false);
      return;
    }

    final result = await context
        .read<NotaSettingsProvider>()
        .updateNotaSettings({
          'cn_nama_outlet': outlet.nama,
          'cn_alamat': outlet.alamat ?? '',
          'cn_kontak': outlet.noHp ?? '',
        });

    if (!mounted) return;

    _showToast(
      result['message'] ?? 'Profil nota berhasil disinkronkan',
      result['success'] == true,
    );
  }

  void _showPreview() {
    final settings = context.read<NotaSettingsProvider>().notaSettings;
    if (settings == null) {
      _showToast('Pengaturan nota belum siap untuk dipreview', false);
      return;
    }

    final previewSettings = settings.copyWith(
      cnFooterNota: _footerNoteController.text.trim(),
      cnFooterWhatsapp: _whatsappNoteController.text.trim(),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotaPreviewPage(previewSettings: previewSettings),
      ),
    );
  }

  Future<void> _pickAndUploadNotaLogo() async {
    final XFile? image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1200,
    );

    if (image == null || !mounted) return;

    final imageBytes = await image.readAsBytes();
    if (!mounted) return;

    final File? croppedFile = await Navigator.of(context).push<File?>(
      MaterialPageRoute(
        builder: (_) => _NotaLogoCropScreen(imageBytes: imageBytes),
      ),
    );

    final File? imageFile = croppedFile;
    if (imageFile == null || !mounted) return;

    final result = await context.read<NotaSettingsProvider>().uploadNotaLogo(
      imageFile,
    );

    if (!mounted) return;

    _showToast(
      result['message'] ?? 'Gagal upload logo nota',
      result['success'] == true,
    );
  }

  Future<void> _deleteNotaLogo() async {
    final result = await context.read<NotaSettingsProvider>().deleteNotaLogo();
    if (!mounted) return;

    _showToast(
      result['message'] ?? 'Gagal menghapus logo nota',
      result['success'] == true,
    );
  }

  Future<void> _refreshData() {
    return context.read<NotaSettingsProvider>().fetchNotaSettings(force: true);
  }

  void _showToast(String message, bool isSuccess) {
    if (!mounted) return;

    CustomToast.show(
      context,
      message: message,
      isError: !isSuccess,
      duration: Duration(seconds: isSuccess ? 2 : 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<NotaSettingsProvider, AppProvider>(
      builder: (context, provider, appProvider, _) {
        final settings = provider.notaSettings;
        _syncDraftFromSettings(settings);

        final outlet = appProvider.outlet;
        final outletName = _pickValue(
          settings?.cnNamaOutlet ?? '',
          outlet?.nama ?? '',
        );
        final outletAddress = _pickValue(
          settings?.cnAlamat ?? '',
          outlet?.alamat ?? '',
        );
        final outletPhone = _pickValue(
          settings?.cnKontak ?? '',
          outlet?.noHp ?? '',
        );
        final printerSize = settings?.cnUkuran ?? 58;
        final showProfileSync = _hasProfileMismatch(
          settings: settings,
          appProvider: appProvider,
        );

        final bottomSafeArea = MediaQuery.paddingOf(context).bottom;

        return AppScaffold(
          backgroundColor: backgroundColor,
          appBar: AppBar(
            title: const Text(
              'Format Nota',
              style: TextStyle(
                color: darkColor,
                fontWeight: AppFont.w800,
                fontSize: 16,
              ),
            ),
            backgroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.chevron_left, color: darkColor, size: 30),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: provider.isLoading && settings == null
              ? const SettingsFormSkeleton()
              : RefreshIndicator(
                  onRefresh: _refreshData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      20,
                      20,
                      bottomSafeArea + 28,
                    ),
                    children: [
                      if (provider.errorMessage != null && settings == null)
                        _buildErrorState(provider.errorMessage!),
                      if (provider.errorMessage == null ||
                          settings != null) ...[
                        _buildSectionTitle(
                          'Profil Nota',
                          showProfileSync
                              ? 'Info outlet di nota belum sinkron. Anda bisa tarik ulang dari profil outlet.'
                              : 'Info outlet yang tampil di nota mengikuti profil outlet aktif.',
                        ),
                        if (showProfileSync)
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: provider.isBusy
                                    ? null
                                    : _syncProfileFromOutlet,
                                icon: provider.isBusy
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: primaryColor,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 16),
                                label: const Text(
                                  'Sinkronkan dari profil outlet',
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: primaryColor,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 0,
                                    vertical: 0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        _buildCardWrapper(
                          child: Column(
                            children: [
                              _buildModernReadOnlyField(
                                Icons.storefront_rounded,
                                'Nama Outlet',
                                outletName,
                              ),
                              const Divider(
                                height: 1,
                                indent: 40,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernReadOnlyField(
                                Icons.location_on_rounded,
                                'Alamat Outlet',
                                outletAddress,
                              ),
                              const Divider(
                                height: 1,
                                indent: 40,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernReadOnlyField(
                                Icons.phone_rounded,
                                'Nomor Kontak',
                                outletPhone,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildSectionTitle(
                          'Pesan Footer',
                          'Edit isi footer cetak dan WhatsApp. Perubahan di area ini disimpan saat Anda menekan tombol simpan.',
                        ),
                        _buildCardWrapper(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildModernMultilineField(
                                label: 'Footer Nota (Cetak)',
                                controller: _footerNoteController,
                                hint:
                                    'Harap membawa bon ini ketika mengambil pakaian',
                                icon: Icons.receipt_long_rounded,
                                templates: _printFooterTemplates,
                              ),
                              const Divider(
                                height: 1,
                                indent: 40,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernMultilineField(
                                label: 'Footer Nota (WhatsApp)',
                                controller: _whatsappNoteController,
                                hint:
                                    'Terima kasih telah menggunakan jasa kami.',
                                icon: Icons.message_rounded,
                                templates: _whatsappFooterTemplates,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildSectionTitle(
                          'Konfigurasi Tampilan',
                          'Toggle dan ukuran kertas tersimpan otomatis. Perubahan footer tidak ikut tersimpan sampai Anda menekan simpan.',
                        ),
                        _buildStatusBanner(),
                        const SizedBox(height: 12),
                        _buildCardWrapper(
                          child: Column(
                            children: [
                              _buildModernToggle(
                                'Tampilkan Logo',
                                settings?.cnSettLogo ?? false,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_logo',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan QR Code',
                                settings?.cnSettQr ?? true,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_qr',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Nama Kasir',
                                settings?.cnSettKasir ?? false,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_kasir',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Keterangan',
                                settings?.cnSettKeterangan ?? true,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_keterangan',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Item Dicuci',
                                settings?.cnSettItemCuci ?? false,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_item_cuci',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Footer Nota',
                                settings?.cnSettNota ?? true,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_nota',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Pembulatan',
                                settings?.cnSettRounding ?? true,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_rounding',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Durasi Layanan',
                                settings?.cnSettDurasi ?? true,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_durasi',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildModernToggle(
                                'Tampilkan Pesan WhatsApp',
                                settings?.cnSettWhatsapp ?? true,
                                provider.isInlineSaving
                                    ? null
                                    : (value) => _handleToggleChange(
                                        'cn_sett_whatsapp',
                                        value,
                                      ),
                              ),
                              const Divider(
                                height: 1,
                                color: Color(0xFFF1F3F5),
                              ),
                              _buildLogoUploadInfo(
                                provider: provider,
                                logoPath: settings?.cnLogo ?? '',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildSectionTitle(
                          'Ukuran Kertas Printer',
                          'Pilih ukuran yang sesuai dengan printer thermal Anda.',
                        ),
                        _buildCardWrapper(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildModernRadioOption(
                                    label: '58 mm',
                                    isSelected: printerSize == 58,
                                    onTap: provider.isInlineSaving
                                        ? null
                                        : () => _handlePrinterSizeChange(58),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildModernRadioOption(
                                    label: '80 mm',
                                    isSelected: printerSize == 80,
                                    onTap: provider.isInlineSaving
                                        ? null
                                        : () => _handlePrinterSizeChange(80),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                        SafeArea(
                          top: false,
                          minimum: const EdgeInsets.only(bottom: 12),
                          child: _buildActionButtons(provider),
                        ),
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }
}

/// Menampilkan perkiraan hasil cetak logo (monokrom 1-bit) memakai konversi
/// yang SAMA dengan jalur cetak (LogoThermal), sehingga user paham tampilan
/// aslinya di struk thermal.
