import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:piposmart_pro/screens/inventory/inventory_categories_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_units_screen.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_stock_form_sheet.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_filter_parts.dart';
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
            icon: const Icon(Icons.chevron_left, size: 20),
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
  late bool _reminderOn =
      ((widget.item?['minimum_stock'] as num?)?.toDouble() ?? 0) > 0;
  String? _inExpenseCategoryID;
  late String _categoryID;
  bool _isSaving = false;
  String? _validationMessage;

  bool get _isEditing => widget.item != null;
  String get _unitDisplay => _unitController.text.trim().isEmpty
      ? 'satuan'
      : _unitController.text.trim();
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
                    const SizedBox(height: 16),
                    _fieldLabel('Nama Item', required: true),
                    const SizedBox(height: 7),
                    _field(
                      _nameController,
                      'Masukkan nama item',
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
                      'Tambahkan keterangan',
                      icon: Icons.notes_rounded,
                    ),
                    if (_isEditing) ...[
                      const SizedBox(height: 22),
                      _sectionLabel('TAMBAH STOK MASUK (OPSIONAL)'),
                      const SizedBox(height: 4),
                      const Text(
                        'Isi bila ada pembelian baru. Stok akan bertambah sesuai kuantitas.',
                        style: TextStyle(fontSize: 11, color: AppPalette.muted),
                      ),
                    ],
                    ..._stockInSection(),
                    const SizedBox(height: 14),
                    _fieldLabel('Supplier'),
                    const SizedBox(height: 7),
                    _field(
                      _supplierController,
                      'Masukkan nama supplier',
                      icon: Icons.storefront_outlined,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pengingat Stok Inventori',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: AppFont.w600,
                                  color: AppPalette.ink,
                                ),
                              ),
                              Text(
                                'Aktifkan untuk mengingatkan saat stok di bawah batas minimum',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _reminderOn,
                          activeTrackColor: AppPalette.primary,
                          onChanged: _isSaving
                              ? null
                              : (v) => setState(() => _reminderOn = v),
                        ),
                      ],
                    ),
                    if (_reminderOn) ...[
                      const SizedBox(height: 8),
                      _fieldLabel('Minimum Kuantitas', required: true),
                      const SizedBox(height: 7),
                      _numberField(
                        _minimumController,
                        '0',
                        icon: Icons.notification_important_outlined,
                        suffixText: _unitDisplay,
                      ),
                    ],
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

  String get _selectedCategoryName => context
      .watch<InventoryProvider>()
      .categories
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

  Future<String?> _pickFromList({
    required String title,
    required List<(String, String)> options,
    required String? selected,
    required String manageLabel,
  }) => showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * .6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(
                      dense: true,
                      title: Text(
                        o.$2,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: o.$1 == selected
                              ? AppFont.w700
                              : AppFont.w500,
                          color: o.$1 == selected
                              ? AppPalette.primary
                              : AppPalette.ink,
                        ),
                      ),
                      trailing: o.$1 == selected
                          ? const Icon(
                              Icons.check_rounded,
                              color: AppPalette.primary,
                              size: 20,
                            )
                          : null,
                      onTap: () => Navigator.pop(ctx, o.$1),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(
                Icons.settings_outlined,
                color: AppPalette.primary,
              ),
              title: Text(
                manageLabel,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: AppFont.w700,
                  color: AppPalette.primary,
                ),
              ),
              onTap: () => Navigator.pop(ctx, '__manage__'),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _showCategoryPicker() async {
    final provider = context.read<InventoryProvider>();
    final picked = await _pickFromList(
      title: 'Pilih Kategori',
      options: [
        for (final c in provider.categories)
          (c['id'].toString(), c['name']?.toString() ?? '-'),
      ],
      selected: _categoryID,
      manageLabel: 'Kelola Kategori',
    );
    if (!mounted || picked == null) return;
    if (picked == '__manage__') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const InventoryCategoriesScreen()),
      );
      if (mounted) setState(() {});
      return;
    }
    setState(() {
      _categoryID = picked;
      _validationMessage = null;
    });
  }

  Future<void> _showUnitPicker() async {
    final provider = context.read<InventoryProvider>();
    if (provider.units.isEmpty) await provider.fetchUnits();
    if (!mounted) return;
    final names = [
      for (final u in provider.units) u['name'].toString(),
      if (provider.units.isEmpty) ...['pcs', 'pack', 'box', 'kg', 'liter'],
    ];
    final current = _unitController.text.trim();
    if (current.isNotEmpty && !names.contains(current))
      names.insert(0, current);
    final picked = await _pickFromList(
      title: 'Pilih Satuan',
      options: [for (final n in names) (n, n)],
      selected: current,
      manageLabel: 'Kelola Satuan',
    );
    if (!mounted || picked == null) return;
    if (picked == '__manage__') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const InventoryUnitsScreen()),
      );
      if (mounted) setState(() {});
      return;
    }
    setState(() => _unitController.text = picked);
  }

  Widget _numberField(
    TextEditingController controller,
    String hint, {
    required IconData icon,
    String? suffixText,
    bool rupiah = false,
  }) => TextField(
    controller: controller,
    enabled: !_isSaving,
    keyboardType: rupiah
        ? TextInputType.number
        : const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      rupiah
          ? InventoryThousandsFormatter()
          : FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d{0,3}')),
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

  Future<void> _pickInDate() async {
    final picked = await showDatePicker(
      context: context,
      builder: inventoryPickerTheme,
      initialDate: _inDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_inDate),
      builder: inventoryPickerTheme,
    );
    if (!mounted) return;
    final t = time ?? TimeOfDay.fromDateTime(_inDate);
    var value = DateTime(
      picked.year,
      picked.month,
      picked.day,
      t.hour,
      t.minute,
    );
    if (value.isAfter(DateTime.now())) value = DateTime.now();
    setState(() => _inDate = value);
  }

  List<Widget> _stockInSection() {
    final kategori = context.watch<KategoriPengeluaranProvider>().kategoriList;
    return [
      const SizedBox(height: 14),
      _fieldLabel('Harga Beli', required: !_isEditing),
      const SizedBox(height: 7),
      _numberField(
        _inPriceController,
        'Harga',
        icon: Icons.payments_outlined,
        suffixText: 'Rp',
        rupiah: true,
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
      const SizedBox(height: 14),
      _fieldLabel('Kuantitas', required: !_isEditing),
      const SizedBox(height: 7),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: _numberField(
              _inQtyController,
              'Masukkan jumlah',
              icon: Icons.add_box_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: _unitField()),
        ],
      ),
      const SizedBox(height: 14),
      _fieldLabel('Tanggal Stok Masuk', required: !_isEditing),
      const SizedBox(height: 7),
      _selectorField(
        value: DateFormat('dd/MM/yyyy  HH:mm').format(_inDate),
        icon: Icons.calendar_month_outlined,
        onTap: _isSaving ? null : _pickInDate,
      ),
    ];
  }

  Future<void> _pickPhoto() async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) {
        Widget option(ImageSource src, IconData icon, String label) => InkWell(
          onTap: () => Navigator.pop(ctx, src),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Icon(icon, size: 30, color: AppPalette.ink),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
        );
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Foto',
                  style: TextStyle(fontSize: 15, fontWeight: AppFont.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    option(
                      ImageSource.camera,
                      Icons.photo_camera_outlined,
                      'Kamera',
                    ),
                    option(ImageSource.gallery, Icons.image_outlined, 'Galeri'),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text(
                      'Batal',
                      style: TextStyle(color: AppPalette.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(
      source: source,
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
    final inQtyRaw = double.tryParse(
      _inQtyController.text.trim().replaceAll(',', '.'),
    );
    if (!_isEditing && (inQtyRaw == null || inQtyRaw <= 0)) {
      setState(() => _validationMessage = 'Kuantitas wajib diisi.');
      return;
    }
    if (!_isEditing &&
        (double.tryParse(_inPriceController.text.trim().replaceAll('.', '')) ??
                0) <=
            0) {
      setState(() => _validationMessage = 'Harga beli wajib diisi.');
      return;
    }
    if (_reminderOn && _minimumController.text.trim().isEmpty) {
      setState(() => _validationMessage = 'Minimum kuantitas wajib diisi.');
      return;
    }
    final stock = 0.0;
    final minimum = _reminderOn
        ? double.tryParse(_minimumController.text.replaceAll(',', '.'))
        : 0.0;
    if (minimum == null || minimum < 0) {
      setState(
        () => _validationMessage = 'Minimum kuantitas harus angka yang valid.',
      );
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
    final inQty = inQtyRaw;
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
      initialStock: stock,
      minimumStock: minimum,
      purchaseTotal: null,
      supplier: _supplierController.text.trim(),
      note: _noteController.text.trim(),
    );
    if (!mounted) return;
    if (saved && inQty != null && inQty > 0) {
      final provider = context.read<InventoryProvider>();
      final result = await provider.batchUpdateStock([
        {
          'item_id':
              context.read<InventoryProvider>().lastSavedItemID ??
              widget.item!['id'].toString(),
          'type': 'in',
          'quantity': inQty,
          'unit': unit,
          'note': _isEditing ? '' : 'Stok awal',
          'date': DateFormat('yyyy-MM-dd HH:mm').format(_inDate),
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
      // Daftar barang sudah dimuat ulang saat item disimpan (stok masih 0),
      // jadi muat ulang lagi setelah stok masuk tercatat.
      if (_photoPath == null) await provider.fetchOverview();
      if (!mounted) return;
    }
    if (saved && _photoPath != null) {
      final provider = context.read<InventoryProvider>();
      final id = provider.lastSavedItemID;
      if (id != null) await provider.uploadItemPhoto(id, _photoPath!);
      if (!mounted) return;
    }
    setState(() => _isSaving = false);
    if (saved) {
      final isNew = !_isEditing;
      final nav = Navigator.of(context);
      nav.pop();
      if (isNew) await showInventoryItemAddedPopup(nav.context);
    } else {
      final message = context.read<InventoryProvider>().error;
      setState(
        () => _validationMessage =
            message ?? 'Barang gagal disimpan. Periksa data lalu coba lagi.',
      );
    }
  }
}

/// Popup "Item Berhasil Ditambahkan".
Future<void> showInventoryItemAddedPopup(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF1E9E4A), width: 3),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 36,
                  color: Color(0xFF1E9E4A),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Item Berhasil Ditambahkan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Item baru berhasil ditambahkan ke daftar inventori.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppPalette.muted),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    backgroundColor: AppPalette.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Selesai',
                    style: TextStyle(fontWeight: AppFont.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
