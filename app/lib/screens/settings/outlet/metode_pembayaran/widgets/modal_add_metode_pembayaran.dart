// ignore_for_file: use_build_context_synchronously

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/config/feature_flags.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart'; // Dibutuhkan untuk inputFormatters
import 'package:provider/provider.dart';
import '../../../../../data/models/metode_pembayaran_model.dart';
import '../../../../../providers/metode_pembayaran_provider.dart';
import '../../../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class ModalAddPayment extends StatefulWidget {
  final PaymentMethod? existing;

  const ModalAddPayment({super.key, this.existing});

  @override
  State<ModalAddPayment> createState() => _ModalAddPaymentState();
}

class _ModalAddPaymentState extends State<ModalAddPayment> {
  final _formKey = GlobalKey<FormState>();

  final _accNumController = TextEditingController();
  final _accHolderController = TextEditingController();
  final _phoneController = TextEditingController();

  String _selectedCategory = "Transfer";
  String _selectedQrisType = "QRIS Outlet Statis";
  String? _selectedBank; // Selected bank dari dropdown
  String? _selectedEwallet; // Selected ewallet dari dropdown
  bool _isActive = true;
  bool _isLoading = false;

  final List<String> _categories = ["Transfer", "E-Wallet", "QRIS"];

  // Dropdown options untuk Bank
  final List<String> _bankOptions = [
    "BCA",
    "BNI",
    "BRI",
    "BSI",
    "CIMB",
    "MANDIRI",
  ];

  // Dropdown options untuk E-Wallet
  final List<String> _ewalletOptions = [
    "DANA",
    "GOPAY",
    "LINK AJA",
    "OVO",
    "SEABANK",
    "SHOPEE PAY",
  ];

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _selectedCategory = e.category;
      if (FeatureFlags.nobuQrisEnabled && e.isNobu) {
        _selectedQrisType = "QRIS Nobu";
      }
      _isActive = e.status == 1;

      // Set selected bank atau ewallet dari data existing
      if (e.category == "Transfer" && e.bankName != null) {
        _selectedBank = _bankOptions.contains(e.bankName!.toUpperCase())
            ? e.bankName!.toUpperCase()
            : null;
      }

      if (e.category == "E-Wallet" && e.ewalletProvider != null) {
        _selectedEwallet =
            _ewalletOptions.contains(e.ewalletProvider!.toUpperCase())
            ? e.ewalletProvider!.toUpperCase()
            : null;
      }

      _accNumController.text = e.accountNumber ?? '';
      _accHolderController.text = e.accountHolder ?? '';
      _phoneController.text = e.phoneNumber ?? '';
    }
  }

  @override
  void dispose() {
    _accNumController.dispose();
    _accHolderController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    // Validasi nama pemilik (WAJIB untuk Transfer dan E-Wallet, OPSIONAL untuk QRIS)
    if (_selectedCategory != "QRIS" &&
        _accHolderController.text.trim().isEmpty) {
      CustomToast.show(
        context,
        message: "Nama Pemilik Rekening / Akun wajib diisi",
        isError: true,
      );
      return;
    }

    // Validasi khusus untuk dropdown
    if (_selectedCategory == "Transfer" && _selectedBank == null) {
      CustomToast.show(
        context,
        message: "Silahkan pilih Bank terlebih dahulu",
        isError: true,
      );
      return;
    }

    if (_selectedCategory == "E-Wallet" && _selectedEwallet == null) {
      CustomToast.show(
        context,
        message: "Silahkan pilih E-Wallet terlebih dahulu",
        isError: true,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      String generatedName = "";
      String generatedDesc = "";

      // Logika Auto-Generate
      if (_selectedCategory == "Transfer") {
        generatedName = "$_selectedBank - TRANSFER";
        generatedDesc = "$_selectedBank ${_accHolderController.text.trim()}";
      } else if (_selectedCategory == "E-Wallet") {
        generatedName = "$_selectedEwallet - E-WALLET";
        generatedDesc = "PEMBAYARAN VIA $_selectedEwallet";
      } else if (_selectedCategory == "QRIS") {
        generatedName = _selectedQrisType == "QRIS Nobu" ? "QRIS Nobu" : "QRIS";
        generatedDesc = _selectedQrisType == "QRIS Nobu"
            ? "Pembayaran QRIS otomatis via Nobu"
            : "Pembayaran QRIS outlet statis";
      }

      final Map<String, dynamic> payload = {
        "name": generatedName,
        "description": generatedDesc,
        "category": _selectedCategory,
        "is_active": _isActive ? 1 : 0, // Convert boolean ke integer
        "status": _isActive ? 1 : 0, // Tambahkan field status juga
      };
      if (_selectedCategory == "QRIS") {
        payload["qris_type"] = _selectedQrisType;
      }

      // Tambahkan account_holder hanya untuk Transfer dan E-Wallet (wajib) atau QRIS jika diisi
      if (_selectedCategory == "Transfer" || _selectedCategory == "E-Wallet") {
        payload["account_holder"] = _accHolderController.text.trim();
      } else if (_selectedCategory == "QRIS" &&
          _accHolderController.text.trim().isNotEmpty) {
        payload["account_holder"] = _accHolderController.text.trim();
      }

      if (_selectedCategory == "Transfer") {
        payload.addAll({
          "bank_name": _selectedBank,
          "account_number": _accNumController.text.trim(),
        });
      } else if (_selectedCategory == "E-Wallet") {
        payload.addAll({
          "ewallet_provider": _selectedEwallet,
          "phone_number": _phoneController.text.trim(),
        });
      }
      // QRIS tidak perlu field tambahan

      // Debug: Print payload
      debugPrint("📤 Payload yang dikirim: $payload");
      debugPrint(
        "📝 Mode: ${widget.existing?.id != null ? 'UPDATE' : 'CREATE'}",
      );

      final res = await context.read<PaymentMethodProvider>().saveMethod(
        payload,
        id: widget.existing?.id,
      );

      debugPrint("📥 Response: $res");

      if (mounted) {
        setState(() => _isLoading = false);
        if (res['success'] == true) {
          CustomToast.show(
            context,
            message: res['message'] ?? 'Berhasil disimpan',
          );
          Navigator.pop(context);
        } else {
          CustomToast.show(
            context,
            message: res['message'] ?? 'Terjadi kesalahan',
            isError: true,
          );
        }
      }
    } catch (e) {
      debugPrint("❌ Error di _handleSave: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        CustomToast.show(
          context,
          message: "Error: ${e.toString()}",
          isError: true,
        );
      }
    }
  }

  static const Color _ink = Color(0xFF2C3E50);
  static const Color _muted = Color(0xFF8B98A8);
  static const Color _border = Color(0xFFE6EAF0);
  static const Color _field = Color(0xFFF7F8FA);

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.existing != null;

    return Dialog(
      backgroundColor: Colors.transparent,
      // Dialog sudah menambahkan viewInsets (keyboard) secara otomatis,
      // jadi jangan ditambahkan lagi di sini.
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(isEdit),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildStatusCard(),
                      const SizedBox(height: 24),
                      _sectionLabel("Kategori"),
                      const SizedBox(height: 10),
                      _buildCategorySegment(),
                      const SizedBox(height: 24),
                      ..._buildCategoryFields(),
                      const SizedBox(height: 24),
                      _buildNotesCard(),
                      const SizedBox(height: 24),
                      _buildSubmitButton(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isEdit) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEdit ? "Edit Metode" : "Tambah Metode",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: AppFont.w900,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  "Metode yang aktif akan tampil di kasir.",
                  style: TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, color: _ink, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: _field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Status aktif",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: _ink,
                  ),
                ),
                Text(
                  _isActive ? "Tampil di kasir" : "Disembunyikan dari kasir",
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          Switch(
            value: _isActive,
            onChanged: (v) => setState(() => _isActive = v),
            activeThumbColor: Colors.white,
            activeTrackColor: AppPalette.primary,
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
    text,
    style: const TextStyle(fontSize: 13, fontWeight: AppFont.w700, color: _ink),
  );

  Widget _buildCategorySegment() {
    final int selectedIndex = _categories
        .indexOf(_selectedCategory)
        .clamp(0, _categories.length - 1);
    final int count = _categories.length;
    // Posisi indikator (-1 .. 1) dari index yang dipilih.
    final double alignX = count == 1
        ? 0
        : -1 + (2 * selectedIndex / (count - 1));

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment(alignX, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: _categories.map((c) {
              final bool selected = _selectedCategory == c;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _selectedCategory = c;
                    _selectedBank = null;
                    _selectedEwallet = null;
                  }),
                  child: Center(
                    child: Text(
                      c,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w700,
                        color: selected ? AppPalette.primary : _muted,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildCategoryFields() {
    if (_selectedCategory == "Transfer") {
      return [
        _sectionLabel("Bank"),
        const SizedBox(height: 8),
        _buildChoiceChips(
          items: _bankOptions,
          selected: _selectedBank,
          onSelected: (v) => setState(() => _selectedBank = v),
        ),
        const SizedBox(height: 16),
        _sectionLabel("Nomor rekening"),
        const SizedBox(height: 8),
        _buildInput(
          controller: _accNumController,
          hint: "Masukkan nomor rekening",
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 16),
        _sectionLabel("Nama pemilik rekening"),
        const SizedBox(height: 8),
        _buildInput(
          controller: _accHolderController,
          hint: "Masukkan nama lengkap",
          caps: true,
        ),
      ];
    }
    if (_selectedCategory == "E-Wallet") {
      return [
        _sectionLabel("E-Wallet"),
        const SizedBox(height: 8),
        _buildChoiceChips(
          items: _ewalletOptions,
          selected: _selectedEwallet,
          onSelected: (v) => setState(() => _selectedEwallet = v),
        ),
        const SizedBox(height: 16),
        _sectionLabel("Nomor handphone"),
        const SizedBox(height: 8),
        _buildInput(
          controller: _phoneController,
          hint: "Contoh: 08123456789",
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 16),
        _sectionLabel("Nama pemilik akun"),
        const SizedBox(height: 8),
        _buildInput(
          controller: _accHolderController,
          hint: "Masukkan nama lengkap",
          caps: true,
        ),
      ];
    }
    // QRIS
    final qrisOptions = [
      "QRIS Outlet Statis",
      if (FeatureFlags.nobuQrisEnabled) "QRIS Nobu",
    ];
    return [
      _sectionLabel("Jenis QRIS"),
      const SizedBox(height: 8),
      _buildChoiceChips(
        items: qrisOptions,
        selected: _selectedQrisType,
        onSelected: (v) => setState(() => _selectedQrisType = v),
      ),
    ];
  }

  Widget _buildChoiceChips({
    required List<String> items,
    required String? selected,
    required ValueChanged<String> onSelected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((item) {
        final bool isSelected = selected == item;
        return GestureDetector(
          onTap: () => onSelected(item),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: isSelected ? AppPalette.primarySoft : _field,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? AppPalette.primary : _border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Text(
              item,
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w700,
                color: isSelected ? AppPalette.primary : _ink,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    bool caps = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: caps
          ? TextCapitalization.characters
          : TextCapitalization.none,
      inputFormatters: caps ? [UpperCaseTextFormatter()] : null,
      style: const TextStyle(fontSize: 14, color: _ink),
      validator: (value) =>
          (value == null || value.trim().isEmpty) ? "Wajib diisi" : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: _muted, fontSize: 13),
        filled: true,
        fillColor: _field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.danger),
        ),
      ),
    );
  }

  Widget _buildNotesCard() {
    final String note = _selectedCategory == "QRIS"
        ? "Sistem membuat metode QRIS otomatis. Tidak ada data tambahan yang perlu diisi."
        : "Nama tampilan dibuat otomatis dari ${_selectedCategory == "Transfer" ? "bank" : "E-Wallet"} yang dipilih. Semua field wajib diisi.";
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppPalette.primary,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              note,
              style: const TextStyle(fontSize: 12, color: _ink, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() => SizedBox(
    width: double.infinity,
    height: 52,
    child: ElevatedButton(
      onPressed: _isLoading ? null : _handleSave,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
      ),
      child: _isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: AppCircularLoader(color: Colors.white, strokeWidth: 2),
            )
          : const Text(
              "Simpan",
              style: TextStyle(fontWeight: AppFont.w800, fontSize: 15),
            ),
    ),
  );
}

// Helper untuk uppercase formatter
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
