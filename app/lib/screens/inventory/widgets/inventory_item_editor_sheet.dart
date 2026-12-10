import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class InventoryItemEditorSheet extends StatefulWidget {
  const InventoryItemEditorSheet({
    super.key,
    required this.categories,
    required this.onSave,
    this.item,
    this.initialCategoryID,
    this.page = false,
  });

  /// Tampil sebagai halaman penuh (bukan bottom sheet).
  final bool page;

  final List<Map<String, dynamic>> categories;
  final Map<String, dynamic>? item;
  final String? initialCategoryID;
  final Future<bool> Function({
    required String name,
    required String categoryID,
    required String unit,
    required String usageUnit,
    required double usageConversion,
    required double initialStock,
    required double minimumStock,
    required double? purchaseTotal,
    required String supplier,
    required String note,
  })
  onSave;

  static Future<void> show(
    BuildContext context, {
    required List<Map<String, dynamic>> categories,
    required Future<bool> Function({
      required String name,
      required String categoryID,
      required String unit,
      required String usageUnit,
      required double usageConversion,
      required double initialStock,
      required double minimumStock,
      required double? purchaseTotal,
      required String supplier,
      required String note,
    })
    onSave,
    Map<String, dynamic>? item,
    String? initialCategoryID,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleSpacing: 0,
          leading: IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            color: AppPalette.ink,
          ),
          title: Text(
            item == null ? 'Tambah Item' : 'Edit Item',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: AppFont.w700,
              color: AppPalette.ink,
            ),
          ),
        ),
        body: InventoryItemEditorSheet(
          categories: categories,
          item: item,
          initialCategoryID: initialCategoryID,
          onSave: onSave,
          page: true,
        ),
      ),
    ),
  );

  @override
  State<InventoryItemEditorSheet> createState() =>
      _InventoryItemEditorSheetState();
}

class _InventoryItemEditorSheetState extends State<InventoryItemEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _usageUnitController;
  late final TextEditingController _usageConversionController;
  late final TextEditingController _stockController;
  late final TextEditingController _minimumController;
  late final TextEditingController _purchaseController;
  late final TextEditingController _supplierController = TextEditingController(
    text: widget.item?['supplier']?.toString() ?? '',
  );
  late final TextEditingController _noteController = TextEditingController(
    text: widget.item?['note']?.toString() ?? '',
  );
  String? _photoPath;
  final _inQtyController = TextEditingController();
  final _inPriceController = TextEditingController();
  DateTime _inDate = DateTime.now();
  bool _inAsExpense = false;
  String? _inExpenseCategoryID;
  late String _categoryID;
  bool _isSaving = false;
  String? _validationMessage;

  bool get _isEditing => widget.item != null;
  String get _unit => _unitController.text.trim().toLowerCase();
  String get _unitDisplay => _unitController.text.trim().isEmpty
      ? 'satuan'
      : _unitController.text.trim();
  bool get _hasSmallerUnit => _unit == 'kg' || _unit == 'liter' || _unit == 'l';

  double? _valueOf(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  String _quantity(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.item?['name']?.toString() ?? '',
    );
    _unitController = TextEditingController(
      text: widget.item?['unit']?.toString() ?? 'pcs',
    );
    _usageUnitController = TextEditingController(
      text: widget.item?['usage_unit']?.toString() ?? '',
    );
    _usageConversionController = TextEditingController(
      text: ((widget.item?['usage_conversion'] as num?)?.toDouble() ?? 0) > 0
          ? _quantity((widget.item!['usage_conversion'] as num).toDouble())
          : '',
    );
    _stockController = TextEditingController();
    _minimumController = TextEditingController(
      text: widget.item == null
          ? ''
          : _quantity((widget.item?['minimum_stock'] as num?)?.toDouble() ?? 0),
    );
    _purchaseController = TextEditingController();
    _categoryID =
        widget.item?['category_id']?.toString() ??
        widget.initialCategoryID ??
        widget.categories.first['id'].toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _usageUnitController.dispose();
    _usageConversionController.dispose();
    _stockController.dispose();
    _minimumController.dispose();
    _purchaseController.dispose();
    _supplierController.dispose();
    _noteController.dispose();
    _inQtyController.dispose();
    _inPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: widget.page
            ? double.infinity
            : MediaQuery.sizeOf(context).height * .9,
      ),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.page)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 14, 12),
                child: Column(
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE4E7EB),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEEE8),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            _isEditing
                                ? Icons.edit_note_rounded
                                : Icons.add_box_outlined,
                            color: AppPalette.primary,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isEditing ? 'Edit Barang' : 'Tambah Barang',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _isEditing
                                    ? 'Perbarui informasi dasar barang.'
                                    : 'Daftarkan barang agar stoknya dapat dipantau.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _isSaving
                              ? null
                              : () => Navigator.pop(context),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF5F6F8),
                          ),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            if (!widget.page)
              const Divider(height: 1, color: Color(0xFFF0F1F3)),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _photoField(),
                    const SizedBox(height: 18),
                    _sectionLabel('INFORMASI BARANG'),
                    const SizedBox(height: 14),
                    _fieldLabel('Nama barang', required: true),
                    const SizedBox(height: 7),
                    _field(
                      _nameController,
                      'Contoh: Deterjen Cair',
                      icon: Icons.inventory_2_outlined,
                    ),
                    const SizedBox(height: 14),
                    _fieldLabel('Kategori', required: true),
                    const SizedBox(height: 7),
                    _selectorField(
                      value: _selectedCategoryName,
                      icon: Icons.category_outlined,
                      onTap: _isSaving ? null : _showCategoryPicker,
                    ),
                    const SizedBox(height: 14),
                    _fieldLabel('Keterangan'),
                    const SizedBox(height: 7),
                    _field(
                      _noteController,
                      'Contoh: Deterjen cair untuk mesin cuci',
                      icon: Icons.notes_rounded,
                    ),
                    const SizedBox(height: 14),
                    _fieldLabel('Supplier'),
                    const SizedBox(height: 7),
                    _field(
                      _supplierController,
                      'Masukkan nama supplier',
                      icon: Icons.storefront_outlined,
                    ),
                    const SizedBox(height: 14),
                    _fieldLabel('Satuan', required: true),
                    const SizedBox(height: 7),
                    _unitField(),
                    const SizedBox(height: 22),
                    _sectionLabel('PENGATURAN STOK'),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F8FA),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AppPalette.primary,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              _isEditing
                                  ? 'Jumlah stok tidak diubah langsung. Untuk menambah stok, isi bagian Tambah Stok Masuk di bawah, atau pakai Sesuaikan Stok.'
                                  : 'Isi stok awal sesuai jumlah barang yang tersedia saat ini. Setelah barang dibuat, perubahan berikutnya dicatat melalui Update Stok.',
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.45,
                                color: AppPalette.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (!_isEditing) ...[
                      _fieldLabel('Stok awal ($_unitDisplay)', required: true),
                      const SizedBox(height: 7),
                      _numberField(
                        _stockController,
                        '0',
                        icon: Icons.inventory_outlined,
                        suffixText: _unitDisplay,
                      ),
                      if (_hasSmallerUnit)
                        _unitHint(_stockController, label: 'Stok awal'),
                      const SizedBox(height: 14),
                      _fieldLabel('Harga pembelian total (opsional)'),
                      const SizedBox(height: 7),
                      _numberField(
                        _purchaseController,
                        'Contoh: 120000',
                        icon: Icons.payments_outlined,
                        suffixText: 'Rp',
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Total harga seluruh stok awal, bukan harga per satuan.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppPalette.muted,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    _fieldLabel(
                      'Batas stok minimum ($_unitDisplay)',
                      required: true,
                    ),
                    const SizedBox(height: 7),
                    _numberField(
                      _minimumController,
                      '0',
                      icon: Icons.notification_important_outlined,
                      suffixText: _unitDisplay,
                    ),
                    if (_hasSmallerUnit)
                      _unitHint(_minimumController, label: 'Batas minimum'),
                    const SizedBox(height: 14),
                    _stockPreview(),
                    if (_isEditing) ..._stockInSection(),
                    if (_validationMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEEEE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: AppPalette.danger,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _validationMessage!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFF0F1F3))),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSaving
                      ? const InventoryShimmerBox(
                          width: 90,
                          height: 12,
                          color: Colors.white,
                        )
                      : Text(
                          _isEditing ? 'SIMPAN PERUBAHAN' : 'TAMBAH BARANG',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _sectionLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 11,
      letterSpacing: .5,
      color: AppPalette.primary,
      fontWeight: AppFont.w800,
    ),
  );

  Widget _fieldLabel(String text, {bool required = false}) => Row(
    children: [
      Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          color: AppPalette.ink,
          fontWeight: AppFont.w700,
        ),
      ),
      if (required)
        const Text(' *', style: TextStyle(color: AppPalette.primary)),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String hint, {
    required IconData icon,
  }) => TextField(
    controller: controller,
    enabled: !_isSaving,
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) {
      if (identical(controller, _usageUnitController)) {
        setState(() => _validationMessage = null);
      } else {
        _clearValidation();
      }
    },
    decoration: _decoration(icon: icon, hint: hint),
  );

  Widget _unitField() => TextField(
    controller: _unitController,
    enabled: !_isSaving,
    readOnly: true,
    onTap: _isSaving ? null : _showUnitPicker,
    decoration: _decoration(
      icon: Icons.straighten_rounded,
      hint: 'Pilih satuan',
    ).copyWith(suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded)),
  );

  String get _selectedCategoryName => widget.categories
      .firstWhere(
        (row) => row['id']?.toString() == _categoryID,
        orElse: () => const {'name': 'Pilih kategori'},
      )['name']
      .toString();

  Widget _selectorField({
    required String value,
    required IconData icon,
    required VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: InputDecorator(
      decoration: _decoration(icon: icon).copyWith(
        enabled: onTap != null,
        suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
      ),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: AppFont.w600,
          color: AppPalette.ink,
        ),
      ),
    ),
  );

  Future<void> _showCategoryPicker() async {
    final searchController = TextEditingController();
    var query = '';
    final selectedID = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final categories = widget.categories.where((row) {
            return row['name'].toString().toLowerCase().contains(query);
          }).toList();
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .78,
            ),
            child: Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE4E7EB),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEEE8),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.category_outlined,
                            size: 22,
                            color: AppPalette.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pilih Kategori',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.categories.length} kategori tersedia',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF5F6F8),
                          ),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: TextField(
                      controller: searchController,
                      autofocus: widget.categories.length > 8,
                      onChanged: (value) => setSheetState(
                        () => query = value.trim().toLowerCase(),
                      ),
                      decoration:
                          _decoration(
                            icon: Icons.search_rounded,
                            hint: 'Cari kategori...',
                          ).copyWith(
                            suffixIcon: query.isEmpty
                                ? null
                                : IconButton(
                                    onPressed: () {
                                      searchController.clear();
                                      setSheetState(() => query = '');
                                    },
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  ),
                          ),
                    ),
                  ),
                  Flexible(
                    fit: FlexFit.loose,
                    child: categories.isEmpty
                        ? const SizedBox(
                            height: 180,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 34,
                                    color: AppPalette.muted,
                                  ),
                                  SizedBox(height: 10),
                                  Text(
                                    'Kategori tidak ditemukan',
                                    style: TextStyle(
                                      color: AppPalette.muted,
                                      fontWeight: AppFont.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: EdgeInsets.fromLTRB(
                              16,
                              2,
                              16,
                              MediaQuery.viewPaddingOf(context).bottom + 32,
                            ),
                            itemCount: categories.length,
                            itemBuilder: (_, index) {
                              final row = categories[index];
                              final id = row['id'].toString();
                              final selected = id == _categoryID;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  onTap: () => Navigator.pop(sheetContext, id),
                                  borderRadius: BorderRadius.circular(14),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppPalette.primarySoft
                                          : const Color(0xFFFAFBFC),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: selected
                                            ? AppPalette.primary.withValues(
                                                alpha: .4,
                                              )
                                            : const Color(0xFFEEF0F3),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? Colors.white
                                                : const Color(0xFFF1F4F7),
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.category_outlined,
                                            size: 19,
                                            color: selected
                                                ? AppPalette.primary
                                                : AppPalette.muted,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            row['name'].toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: AppPalette.ink,
                                              fontWeight: selected
                                                  ? AppFont.w700
                                                  : AppFont.w500,
                                            ),
                                          ),
                                        ),
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 160,
                                          ),
                                          child: selected
                                              ? const Icon(
                                                  Icons.check_circle_rounded,
                                                  key: ValueKey('selected'),
                                                  size: 22,
                                                  color: AppPalette.primary,
                                                )
                                              : const Icon(
                                                  Icons.chevron_right_rounded,
                                                  key: ValueKey('unselected'),
                                                  size: 21,
                                                  color: AppPalette.muted,
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchController.dispose();
    if (selectedID != null && mounted) {
      setState(() {
        _categoryID = selectedID;
        _validationMessage = null;
      });
    }
  }

  Future<void> _showUnitPicker() async {
    const defaults = [
      ('pcs', 'Satuan barang'),
      ('pack', 'Kemasan'),
      ('box', 'Kotak'),
      ('roll', 'Gulungan'),
      ('kg', 'Kilogram'),
      ('gram', 'Gram'),
      ('liter', 'Liter'),
      ('ml', 'Mililiter'),
      ('botol', 'Botol'),
      ('lembar', 'Lembar'),
    ];
    final provider = context.read<InventoryProvider>();
    if (provider.units.isEmpty) await provider.fetchUnits();
    if (!mounted) return;
    final labels = {for (final d in defaults) d.$1: d.$2};
    final units = provider.units.isEmpty
        ? defaults
        : [
            for (final u in provider.units)
              (
                u['name'].toString(),
                labels[u['name'].toString().toLowerCase()] ?? '',
              ),
          ];
    final selectedUnit = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .65,
            ),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE4E7EB),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Pilih Satuan',
                    style: TextStyle(fontSize: 20, fontWeight: AppFont.w800),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Gunakan satuan yang konsisten untuk pencatatan stok.',
                    style: TextStyle(fontSize: 12, color: AppPalette.muted),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: units.map((unit) {
                      final selected = _unitController.text == unit.$1;
                      return ChoiceChip(
                        showCheckmark: false,
                        selected: selected,
                        selectedColor: AppPalette.primary,
                        backgroundColor: const Color(0xFFF5F7F9),
                        side: BorderSide.none,
                        onSelected: (_) => Navigator.pop(sheetContext, unit.$1),
                        label: Text(
                          unit.$2.isEmpty ? unit.$1 : '${unit.$1} · ${unit.$2}',
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: selected ? Colors.white : AppPalette.ink,
                          fontWeight: selected ? AppFont.w700 : AppFont.w500,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (selectedUnit != null && mounted) {
      setState(() {
        _unitController.text = selectedUnit;
        _validationMessage = null;
      });
    }
  }

  Widget _numberField(
    TextEditingController controller,
    String hint, {
    required IconData icon,
    String? suffixText,
  }) => TextField(
    controller: controller,
    enabled: !_isSaving,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d{0,3}')),
    ],
    onChanged: (_) => setState(() => _validationMessage = null),
    decoration: _decoration(icon: icon, hint: hint).copyWith(
      suffixText: suffixText,
      suffixStyle: const TextStyle(
        fontSize: 13,
        color: AppPalette.ink,
        fontWeight: AppFont.w700,
      ),
    ),
  );

  Widget _unitHint(TextEditingController controller, {required String label}) {
    final value = _valueOf(controller);
    final isKg = _unit == 'kg';
    final smallerUnit = isKg ? 'gram' : 'ml';
    final conversion = value == null
        ? null
        : '${_quantity(value)} ${_unitDisplay.toUpperCase()} = '
              '${_quantity(value * 1000)} $smallerUnit';
    return Padding(
      padding: const EdgeInsets.only(top: 7, left: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 15,
            color: AppPalette.info,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              conversion ??
                  '$label dapat memakai desimal, contoh 0,1 ${_unitDisplay.toUpperCase()} = 100 $smallerUnit.',
              style: const TextStyle(
                fontSize: 11,
                height: 1.35,
                color: AppPalette.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stockPreview() {
    final stock = _isEditing
        ? (widget.item?['stock'] as num?)?.toDouble() ?? 0
        : _valueOf(_stockController) ?? 0;
    final minimum = _valueOf(_minimumController) ?? 0;
    final isEmpty = stock <= 0;
    final isLow = !isEmpty && stock <= minimum;
    final status = isEmpty ? 'HABIS' : (isLow ? 'HAMPIR HABIS' : 'AMAN');
    final statusColor = isEmpty
        ? AppPalette.danger
        : (isLow ? AppPalette.warning : AppPalette.success);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pratinjau status stok',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppPalette.ink,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 10,
                    color: statusColor,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            '${_isEditing ? 'Stok saat ini' : 'Stok awal'}: '
            '${_quantity(stock)} $_unitDisplay',
            style: const TextStyle(fontSize: 12, color: AppPalette.ink),
          ),
          const SizedBox(height: 4),
          Text(
            'Peringatan stok hampir habis saat stok kurang dari atau sama dengan '
            '${_quantity(minimum)} $_unitDisplay.',
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
          if (_hasSmallerUnit) ...[
            const SizedBox(height: 8),
            Text(
              'Batas minimum mengikuti satuan ${_unitDisplay.toUpperCase()}, '
              'bukan jumlah lembar atau pcs.',
              style: const TextStyle(
                fontSize: 11,
                height: 1.35,
                color: AppPalette.primary,
                fontWeight: AppFont.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _decoration({required IconData icon, String? hint}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppPalette.muted),
        prefixIcon: Icon(icon, size: 20, color: AppPalette.muted),
        filled: true,
        fillColor: const Color(0xFFFAFBFC),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE6EAF0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppPalette.primary, width: 1.4),
        ),
      );

  void _clearValidation() {
    if (_validationMessage != null) {
      setState(() => _validationMessage = null);
    }
  }

  List<Widget> _stockInSection() {
    final kategori = context.watch<KategoriPengeluaranProvider>().kategoriList;
    return [
      const SizedBox(height: 22),
      _sectionLabel('TAMBAH STOK MASUK (OPSIONAL)'),
      const SizedBox(height: 6),
      const Text(
        'Isi bila ada pembelian baru. Stok akan bertambah sesuai kuantitas.',
        style: TextStyle(fontSize: 11, color: AppPalette.muted),
      ),
      const SizedBox(height: 12),
      _fieldLabel('Kuantitas ($_unitDisplay)'),
      const SizedBox(height: 7),
      _numberField(
        _inQtyController,
        'Masukkan jumlah stok',
        icon: Icons.add_box_outlined,
        suffixText: _unitDisplay,
      ),
      const SizedBox(height: 14),
      _fieldLabel('Tanggal Stok Masuk'),
      const SizedBox(height: 7),
      _selectorField(
        value: DateFormat('dd/MM/yyyy').format(_inDate),
        icon: Icons.calendar_month_outlined,
        onTap: _isSaving
            ? null
            : () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _inDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _inDate = picked);
              },
      ),
      const SizedBox(height: 14),
      _fieldLabel('Harga Beli (total)'),
      const SizedBox(height: 7),
      _numberField(
        _inPriceController,
        '0',
        icon: Icons.payments_outlined,
        suffixText: 'Rp',
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dicatat Sebagai Pengeluaran',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w600,
                    color: AppPalette.ink,
                  ),
                ),
                Text(
                  'Aktifkan untuk mencatat pembelian ini sebagai pengeluaran',
                  style: TextStyle(fontSize: 10.5, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          Switch(
            value: _inAsExpense,
            activeTrackColor: AppPalette.primary,
            onChanged: (v) {
              setState(() => _inAsExpense = v);
              if (v && kategori.isEmpty) {
                context
                    .read<KategoriPengeluaranProvider>()
                    .fetchKategoriPengeluaran();
              }
            },
          ),
        ],
      ),
      if (_inAsExpense) ...[
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _inExpenseCategoryID,
          isExpanded: true,
          dropdownColor: Colors.white,
          hint: const Text('Pilih Pengeluaran'),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: const Color(0xFFF8F9FB),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE4E7EB)),
            ),
          ),
          items: [
            for (final k in kategori)
              DropdownMenuItem(value: k.id.toString(), child: Text(k.kategori)),
          ],
          onChanged: (v) => setState(() => _inExpenseCategoryID = v),
        ),
      ],
    ];
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1400,
      imageQuality: 85,
    );
    if (file != null && mounted) setState(() => _photoPath = file.path);
  }

  Widget _photoField() {
    final remote = ApiClient.resolveUploadUrl(
      widget.item?['photo']?.toString(),
    );
    final hasPhoto = _photoPath != null || remote.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Upload Foto'),
        const SizedBox(height: 7),
        InkWell(
          onTap: _isSaving ? null : _pickPhoto,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            height: 170,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5F6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF3A6B1)),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasPhoto
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      _photoPath != null
                          ? Image.file(File(_photoPath!), fit: BoxFit.contain)
                          : Image.network(remote, fit: BoxFit.contain),
                      Positioned(
                        bottom: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppPalette.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Ganti',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: AppFont.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 34,
                        color: AppPalette.primary,
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Pilih foto item',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppPalette.primary,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final unit = _unitController.text.trim();
    if (name.isEmpty) {
      setState(() => _validationMessage = 'Nama barang wajib diisi.');
      return;
    }
    if (unit.isEmpty) {
      setState(() => _validationMessage = 'Satuan barang wajib diisi.');
      return;
    }
    if (!_isEditing && _stockController.text.trim().isEmpty) {
      setState(() => _validationMessage = 'Stok awal wajib diisi.');
      return;
    }
    if (_minimumController.text.trim().isEmpty) {
      setState(() => _validationMessage = 'Batas stok minimum wajib diisi.');
      return;
    }
    final stock = double.tryParse(_stockController.text.replaceAll(',', '.'));
    final minimum = double.tryParse(
      _minimumController.text.replaceAll(',', '.'),
    );
    if ((!_isEditing && stock == null) || minimum == null) {
      setState(
        () => _validationMessage = 'Stok harus berupa angka yang valid.',
      );
      return;
    }
    if ((stock ?? 0) < 0 || minimum < 0) {
      setState(() => _validationMessage = 'Stok tidak boleh bernilai negatif.');
      return;
    }
    final usageUnit = _usageUnitController.text.trim();
    final usageConversion =
        double.tryParse(
          _usageConversionController.text.trim().replaceAll(',', '.'),
        ) ??
        0;
    if (usageUnit.isNotEmpty && usageConversion <= 0) {
      setState(
        () => _validationMessage =
            'Isi jumlah $usageUnit dalam 1 $unit dengan angka lebih dari 0.',
      );
      return;
    }
    final inQty = _isEditing
        ? double.tryParse(_inQtyController.text.trim().replaceAll(',', '.'))
        : null;
    final inPrice = double.tryParse(
      _inPriceController.text.trim().replaceAll('.', '').replaceAll(',', '.'),
    );
    if (inQty != null && inQty > 0 && _inAsExpense) {
      if ((inPrice ?? 0) <= 0) {
        setState(
          () => _validationMessage =
              'Isi harga beli untuk dicatat sebagai pengeluaran.',
        );
        return;
      }
      if (_inExpenseCategoryID == null) {
        setState(() => _validationMessage = 'Pilih kategori pengeluaran.');
        return;
      }
    }
    setState(() => _validationMessage = null);
    setState(() => _isSaving = true);
    final saved = await widget.onSave(
      name: name,
      categoryID: _categoryID,
      unit: unit,
      usageUnit: usageUnit,
      usageConversion: usageUnit.isEmpty ? 0 : usageConversion,
      initialStock: stock ?? 0,
      minimumStock: minimum,
      purchaseTotal: _valueOf(_purchaseController),
      supplier: _supplierController.text.trim(),
      note: _noteController.text.trim(),
    );
    if (!mounted) return;
    if (saved && inQty != null && inQty > 0) {
      final provider = context.read<InventoryProvider>();
      final result = await provider.batchUpdateStock([
        {
          'item_id': widget.item!['id'].toString(),
          'type': 'in',
          'quantity': inQty,
          'unit': unit,
          'note': '',
          'date': DateFormat('yyyy-MM-dd').format(_inDate),
          'purchase_total': inPrice ?? 0,
          'supplier': _supplierController.text.trim(),
          if (_inAsExpense) 'expense_category_id': _inExpenseCategoryID,
        },
      ]);
      if (!mounted) return;
      if (result == null) {
        setState(() {
          _isSaving = false;
          _validationMessage =
              'Data item tersimpan, tetapi stok masuk gagal: ${provider.error ?? 'coba lagi'}';
        });
        return;
      }
    }
    if (saved && _photoPath != null) {
      final provider = context.read<InventoryProvider>();
      final id = provider.lastSavedItemID;
      if (id != null) await provider.uploadItemPhoto(id, _photoPath!);
      if (!mounted) return;
    }
    setState(() => _isSaving = false);
    if (saved) {
      Navigator.pop(context);
    } else {
      final message = context.read<InventoryProvider>().error;
      setState(
        () => _validationMessage =
            message ?? 'Barang gagal disimpan. Periksa data lalu coba lagi.',
      );
    }
  }
}
