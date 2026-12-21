// ignore_for_file: use_build_context_synchronously

import 'package:piposmart_pro/data/models/service_model.dart';
import 'package:piposmart_pro/core/utils/layanan_icon_resolver.dart';
import 'package:piposmart_pro/core/utils/image_picker_helper.dart';
import 'package:piposmart_pro/core/utils/layanan_icon_uploader.dart';
import 'package:piposmart_pro/core/utils/upload_image_helper.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import '../../../../providers/service_provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class AddProductScreen extends StatefulWidget {
  final ServiceProduct? existingProduct;
  const AddProductScreen({super.key, this.existingProduct});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _durationController = TextEditingController();
  final _minimumOrderController = TextEditingController();
  final _customUnitController = TextEditingController();
  static const String _lainnyaUnit = "Lainnya (isi sendiri)";

  String _selectedUnit = "Pilih salah satu";
  String _selectedDurationUnit = "Hari";
  // Kosong = belum pilih icon ("No icon"), tidak otomatis boneka.
  String _selectedIcon = '';
  bool _isUploadingIcon = false;
  bool _hasMinimumOrder = false;

  final Map<String, int> _priorityOptions = {
    "Normal": 0,
    "Sedang": 10,
    "Tinggi / Ekspres": 20,
  };
  String _selectedPriorityLabel = "Normal";

  // ==================== ICON LIST ====================
  static const List<String> iconList = layananIconAssetNames;

  @override
  void initState() {
    super.initState();
    if (widget.existingProduct != null) {
      _initializeFromExisting();
    }
  }

  void _initializeFromExisting() {
    final p = widget.existingProduct!;
    _nameController.text = p.name;
    _priceController.text = CurrencyFormatter.formatNumberToInput(p.price);
    _durationController.text = p.duration.toString();
    _hasMinimumOrder = p.minimalOrder != null;
    if (p.minimalOrder != null) {
      final value = p.minimalOrder!;
      _minimumOrderController.text = value % 1 == 0
          ? value.toStringAsFixed(0)
          : value.toString();
    }
    _selectedUnit = _displayUnitLabel(p.unit);
    if (_selectedUnit == _lainnyaUnit) _customUnitController.text = p.unit;
    _selectedDurationUnit = p.durationUnit;
    _selectedIcon = isCustomLayananIcon(p.iconPath)
        ? p.iconPath
        : (resolveLayananIconFileName(p.iconPath) ?? '');

    // Set selected priority label based on integer value
    _selectedPriorityLabel = _priorityOptions.entries
        .firstWhere(
          (e) => e.value == p.priority,
          orElse: () => const MapEntry("Normal", 0),
        )
        .key;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _customUnitController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    _minimumOrderController.dispose();
    super.dispose();
  }

  /// Satuan yang akan disimpan: pilihan tetap, atau teks buatan sendiri.
  String get _unitValue {
    if (_selectedUnit == _lainnyaUnit) {
      return _customUnitController.text.trim();
    }
    return _selectedUnit.contains('(')
        ? _selectedUnit.split('(')[1].replaceAll(')', '')
        : _selectedUnit;
  }

  String _displayUnitLabel(String unit) {
    switch (unit.toLowerCase()) {
      case 'kg':
        return "Kilogram (kg)";
      case 'pcs':
        return "Pieces (pcs)";
      case 'm':
      case 'm2':
      case 'm²':
        return "Meter Persegi (m²)";
      default:
        return _lainnyaUnit;
    }
  }

  void _showPicker({
    required String title,
    required List<String> options,
    required String currentValue,
    required Function(String) onSelected,
  }) {
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(fontSize: 16, color: Colors.black),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: options
                    .map(
                      (option) => Material(
                        color: Colors.white,
                        child: InkWell(
                          onTap: () {
                            onSelected(option);
                            Navigator.pop(context);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 20,
                            ),
                            child: Text(
                              option,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: currentValue == option
                                    ? AppPalette.primary
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  void _showIconPicker() {
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Pilih Icon Produk",
              style: TextStyle(fontSize: 18, color: Colors.black),
            ),
            const SizedBox(height: 25),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: iconList.length + 1,
              itemBuilder: (context, index) {
                // Tile pertama = "No icon" (tanpa gambar).
                final icon = index == 0 ? '' : iconList[index - 1];
                final isSelected = _selectedIcon == icon;

                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedIcon = icon);
                    Navigator.pop(context);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFF1F7FF)
                          : const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppPalette.primary
                            : Colors.grey.shade200,
                        width: isSelected ? 2.5 : 2,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: AppPalette.primary.withValues(
                                  alpha: 0.2,
                                ),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : [],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: icon.isEmpty
                          ? _noIconPlaceholder(size: 22)
                          : _buildProductImage(icon),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ManagementScaffold(
      title: widget.existingProduct != null ? 'Edit Produk' : 'Tambah Produk',
      subtitle: 'Atur nama, harga, dan durasi pengerjaan.',
      actionLabel: widget.existingProduct != null
          ? 'Simpan Perubahan'
          : 'Tambah Produk',
      actionIcon: Icons.check_rounded,
      onAction: _saveProduct,
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        children: [
          ManagementCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ManagementFieldLabel('Nama layanan'),
                Row(
                  children: [
                    Expanded(
                      child: ManagementTextField(
                        controller: _nameController,
                        hint: 'Contoh: Reguler, Express, Kilat',
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _showIconPicker,
                      child: Container(
                        width: 52,
                        height: 52,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppPalette.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: _isUploadingIcon
                            ? const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : _selectedIcon.isEmpty
                            ? _noIconPlaceholder(size: 26)
                            : _buildProductImage(_selectedIcon),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isUploadingIcon ? null : _uploadCustomIcon,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppPalette.primary,
                          side: BorderSide(
                            color: AppPalette.primary.withValues(alpha: 0.35),
                          ),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                        label: const Text("Upload foto"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _showIconPicker,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppPalette.primary,
                          side: BorderSide(
                            color: AppPalette.primary.withValues(alpha: 0.35),
                          ),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.category_outlined, size: 16),
                        label: const Text("Upload icon"),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const ManagementFieldLabel('Satuan'),
                _buildPickerField(
                  title: 'Pilih Satuan',
                  value: _selectedUnit,
                  options: const [
                    "Kilogram (kg)",
                    "Pieces (pcs)",
                    "Meter Persegi (m²)",
                    _lainnyaUnit,
                  ],
                  onSelected: (val) => setState(() => _selectedUnit = val),
                ),
                if (_selectedUnit == _lainnyaUnit) ...[
                  const SizedBox(height: 12),
                  ManagementTextField(
                    controller: _customUnitController,
                    label: 'Nama satuan',
                    hint: 'Contoh: Helai, Set, Stel',
                  ),
                ],
                const SizedBox(height: 16),
                ManagementTextField(
                  controller: _priceController,
                  label: _priceLabel,
                  hint: '0',
                  prefixText: 'Rp ',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (v) {
                    final formatted = CurrencyFormatter.formatInputToRupiah(v);
                    _priceController.value = TextEditingValue(
                      text: formatted,
                      selection: TextSelection.collapsed(
                        offset: formatted.length,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          ManagementCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ManagementFieldLabel('Waktu pengerjaan'),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ManagementTextField(
                        controller: _durationController,
                        hint: '0',
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: _buildPickerField(
                        title: 'Pilih Durasi',
                        value: _selectedDurationUnit,
                        options: const ["Hari", "Jam", "Minggu"],
                        onSelected: (val) => _selectedDurationUnit = val,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const ManagementFieldLabel('Prioritas pengerjaan'),
                _buildPickerField(
                  title: 'Pilih Prioritas',
                  value: _selectedPriorityLabel,
                  options: _priorityOptions.keys.toList(),
                  onSelected: (val) => _selectedPriorityLabel = val,
                ),
              ],
            ),
          ),
          ManagementCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ManagementFieldLabel('Minimal order'),
                ManagementSegment(
                  options: const ['Tanpa minimal', 'Set minimal'],
                  selected: _hasMinimumOrder ? 1 : 0,
                  onChanged: (i) => setState(() {
                    _hasMinimumOrder = i == 1;
                    if (i == 0) _minimumOrderController.clear();
                  }),
                ),
                if (_hasMinimumOrder) ...[
                  const SizedBox(height: 12),
                  ManagementTextField(
                    controller: _minimumOrderController,
                    hint: 'Contoh: 3',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPickerField({
    required String title,
    required String value,
    required List<String> options,
    required ValueChanged<String> onSelected,
  }) {
    return ManagementSelector(
      value: value,
      placeholder: value.contains('Pilih'),
      onTap: () => _showPicker(
        title: title,
        options: options,
        currentValue: value,
        onSelected: (val) => setState(() => onSelected(val)),
      ),
    );
  }

  Widget _noIconPlaceholder({double size = 24}) {
    return Center(
      child: Icon(
        Icons.hide_image_outlined,
        color: Colors.grey.shade400,
        size: size,
      ),
    );
  }

  Widget _buildProductImage(String fileName) {
    return AppAssetImage(
      resolveLayananIconPath(fileName),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorWidget: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Icon(
            Icons.checkroom_rounded,
            color: Colors.grey.shade400,
            size: 28,
          ),
        ),
      ),
    );
  }

  /// Pilih gambar dari galeri, kompres di belakang layar, lalu unggah sebagai icon.
  Future<void> _uploadCustomIcon() async {
    final picked = await ImagePickerHelper.pickImageFromGallery(context);
    if (picked == null || !mounted) return;

    setState(() => _isUploadingIcon = true);
    try {
      final compressed = await UploadImageHelper.compressImage(
        picked,
        maxWidth: 512,
        quality: 85,
        prefix: 'icon',
      );
      final url = await uploadLayananIcon(compressed);
      if (mounted) setState(() => _selectedIcon = url);
    } catch (e) {
      if (mounted) {
        _showError(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isUploadingIcon = false);
    }
  }

  Future<void> _saveProduct() async {
    if (_nameController.text.trim().isEmpty) {
      _showError("Nama layanan tidak boleh kosong!");
      return;
    }
    if (_nameController.text.trim().length < 3) {
      _showError("Nama layanan minimal 3 karakter!");
      return;
    }

    if (_selectedUnit == "Pilih salah satu") {
      _showError("Pilih satuan produk!");
      return;
    }
    if (_selectedUnit == _lainnyaUnit && _unitValue.isEmpty) {
      _showError("Isi nama satuan!");
      return;
    }

    final priceValue = CurrencyFormatter.parseRupiahToInt(
      _priceController.text,
    ).toDouble();
    if (priceValue <= 0) {
      _showError("Harga produk harus lebih dari 0!");
      return;
    }

    if (_durationController.text.isEmpty || _durationController.text == "0") {
      _showError("Isi durasi pengerjaan!");
      return;
    }

    double? minimalOrder;
    if (_hasMinimumOrder) {
      final minText = _minimumOrderController.text.trim();
      if (minText.isEmpty) {
        _showError("Isi minimal order!");
        return;
      }
      minimalOrder = double.tryParse(minText.replaceAll(',', '.'));
      if (minimalOrder == null || minimalOrder <= 0) {
        _showError("Minimal order harus lebih dari 0!");
        return;
      }
    }

    String displayUnit = _unitValue;

    // Satuan luas ditampilkan "m²" tapi disimpan ternormalisasi "m" (konvensi backend).
    if (displayUnit == 'm²' || displayUnit == 'm2') {
      displayUnit = 'm';
    }

    final newProduct = ServiceProduct(
      id:
          widget.existingProduct?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      price: priceValue,
      unit: displayUnit,
      minimalOrder: minimalOrder,
      duration: int.tryParse(_durationController.text) ?? 1,
      durationUnit: _selectedDurationUnit,
      // Tanpa icon yang dipilih: simpan kosong, jangan diisi icon bawaan.
      iconPath: _selectedIcon.isEmpty
          ? ''
          : resolveLayananIconPath(_selectedIcon),
      priority: _priorityOptions[_selectedPriorityLabel] ?? 0,
    );

    final result = widget.existingProduct != null
        ? context.read<ServiceProvider>().updateProduct(newProduct)
        : context.read<ServiceProvider>().addProduct(newProduct);

    if (result['success'] ?? false) {
      if (mounted) {
        CustomToast.show(context, message: "Berhasil disimpan");
        Navigator.pop(context);
      }
    } else {
      _showError(result['message'] ?? "Gagal menyimpan produk");
    }
  }

  void _showError(String message) {
    CustomToast.show(context, message: message, isError: true);
  }

  String get _priceLabel =>
      _selectedUnit.contains("Pilih") ? "Harga Satuan" : "Harga / $_unitValue";
}
