import 'package:flutter/material.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_filter_parts.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

/// Sheet "Tambah Stok" (type `in`) / "Kurangi Stok" (type `out`).
/// Mengembalikan true bila stok tersimpan.
class InventoryStockFormSheet extends StatefulWidget {
  const InventoryStockFormSheet({
    super.key,
    required this.type,
    this.initialItemID,
    this.adjust = false,
  });

  final String type;
  final String? initialItemID;

  /// Mode "Sesuaikan Stok": satu sheet dengan pilihan Tambah/Kurangi.
  final bool adjust;

  static Future<bool> show(
    BuildContext context, {
    required String type,
    String? initialItemID,
    bool adjust = false,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InventoryStockFormSheet(
        type: type,
        initialItemID: initialItemID,
        adjust: adjust,
      ),
    );
    if (saved == true && context.mounted) {
      await showInventoryStockSuccess(context);
    }
    return saved == true;
  }

  @override
  State<InventoryStockFormSheet> createState() =>
      _InventoryStockFormSheetState();
}

class _InventoryStockFormSheetState extends State<InventoryStockFormSheet> {
  final _qty = TextEditingController();
  final _price = TextEditingController();
  final _supplier = TextEditingController();
  final _note = TextEditingController();
  String? _itemID;
  String? _unit;
  DateTime _date = DateTime.now();
  bool _asExpense = false;
  String? _expenseCategoryID;
  bool _saving = false;
  Map<String, String> _errors = {};

  late String _type = widget.type;
  bool get _isIn => _type == 'in';

  @override
  void initState() {
    super.initState();
    for (final c in [_qty, _price, _note]) {
      c.addListener(_onFieldChanged);
    }
    final items = context.read<InventoryProvider>().items;
    if (widget.initialItemID != null &&
        items.any((i) => i['id']?.toString() == widget.initialItemID)) {
      _selectItem(widget.initialItemID);
    }
    if (_isIn) {
      final kp = context.read<KategoriPengeluaranProvider>();
      if (kp.kategoriList.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => kp.fetchKategoriPengeluaran(),
        );
      }
    }
  }

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _supplier.dispose();
    _note.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get _item {
    for (final i in context.read<InventoryProvider>().items) {
      if (i['id']?.toString() == _itemID) return i;
    }
    return null;
  }

  List<String> get _units {
    final item = _item;
    if (item == null) return const [];
    final base = item['unit']?.toString() ?? '';
    final usage = item['usage_unit']?.toString() ?? '';
    return [
      if (base.isNotEmpty) base,
      if (usage.isNotEmpty && usage != base) usage,
    ];
  }

  /// Stok tersedia dalam satuan yang dipilih (untuk Kurangi Stok).
  double? get _available {
    final item = _item;
    if (item == null) return null;
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final usage = item['usage_unit']?.toString() ?? '';
    final conversion = (item['usage_conversion'] as num?)?.toDouble() ?? 0;
    if (usage.isNotEmpty && _unit == usage && usage != item['unit']) {
      return conversion > 0 ? stock * conversion : stock;
    }
    return stock;
  }

  void _selectItem(String? id) {
    _itemID = id;
    final units = _units;
    _unit = units.isEmpty ? null : units.first;
  }

  double? _parseQty(String raw) =>
      double.tryParse(raw.replaceAll(',', '.').trim());
  double? _parsePrice(String raw) =>
      double.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      builder: inventoryPickerTheme,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
      builder: inventoryPickerTheme,
    );
    if (!mounted) return;
    final t = time ?? TimeOfDay.fromDateTime(_date);
    var value = DateTime(
      picked.year,
      picked.month,
      picked.day,
      t.hour,
      t.minute,
    );
    if (value.isAfter(DateTime.now())) value = DateTime.now();
    setState(() => _date = value);
  }

  void _onFieldChanged() {
    if (_errors.isNotEmpty || mounted) setState(() => _errors = {});
  }

  bool get _canSave {
    if (_itemID == null) return false;
    final qty = _parseQty(_qty.text);
    if (qty == null || qty <= 0) return false;
    if (_isIn) {
      final price = _parsePrice(_price.text);
      if (price == null || price <= 0) return false;
      if (_asExpense && _expenseCategoryID == null) return false;
    } else {
      if (_note.text.trim().isEmpty) return false;
      if (qty > (_available ?? 0)) return false;
    }
    return true;
  }

  Widget _error(String key) {
    final text = _errors[key];
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5, left: 2),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, color: AppPalette.danger),
      ),
    );
  }

  Future<void> _addNewItem() async {
    final provider = context.read<InventoryProvider>();
    provider.lastSavedItemID = null;
    await InventoryItemEditorSheet.show(
      context,
      categories: provider.categories,
      onSave:
          ({
            required name,
            required categoryID,
            required unit,
            required usageUnit,
            required usageConversion,
            required initialStock,
            required minimumStock,
            required purchaseTotal,
            required supplier,
            required note,
          }) => provider.saveItem(
            name: name,
            categoryID: categoryID,
            unit: unit,
            usageUnit: usageUnit,
            usageConversion: usageConversion,
            initialStock: initialStock,
            minimumStock: minimumStock,
            purchaseTotal: purchaseTotal,
            supplier: supplier,
            note: note,
          ),
    );
    if (!mounted) return;
    final id = provider.lastSavedItemID;
    if (id != null) setState(() => _selectItem(id));
  }

  Future<void> _save() async {
    final qty = _parseQty(_qty.text);
    final price = _parsePrice(_price.text);
    final errors = <String, String>{};
    if (_itemID == null) errors['item'] = 'Pilih item terlebih dahulu';
    if (qty == null || qty <= 0) errors['qty'] = 'Kuantitas wajib diisi';
    if (_isIn && (price == null || price <= 0)) {
      errors['price'] = 'Harga beli wajib diisi';
    }
    if (_isIn && _asExpense && _expenseCategoryID == null) {
      errors['expense'] = 'Pilih kategori pengeluaran';
    }
    final available = _available;
    if (!_isIn &&
        qty != null &&
        qty > 0 &&
        available != null &&
        qty > available) {
      errors['qty'] = available <= 0
          ? 'Stok item ini sudah habis'
          : 'Melebihi stok tersedia (${_fmt(available)} ${_unit ?? ''})';
    }
    if (!_isIn && _note.text.trim().isEmpty) {
      errors['note'] = 'Alasan stok keluar wajib diisi';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() => _saving = true);
    final provider = context.read<InventoryProvider>();
    final result = await provider.batchUpdateStock([
      {
        'item_id': _itemID,
        'type': _type,
        'quantity': qty,
        'unit': _unit ?? '',
        'note': _note.text.trim(),
        'date': DateFormat('yyyy-MM-dd HH:mm').format(_date),
        if (_isIn) 'purchase_total': price,
        if (_isIn) 'supplier': _supplier.text.trim(),
        if (_isIn && _asExpense) 'expense_category_id': _expenseCategoryID,
      },
    ]);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result == null) {
      CustomToast.show(
        context,
        message: provider.error ?? 'Stok gagal disimpan',
        isError: true,
      );
      return;
    }
    await provider.fetchOverview();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<InventoryProvider>().items;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: media.size.height * .92),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDDE1E6),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.adjust
                                    ? 'Sesuaikan Stok'
                                    : (_isIn ? 'Tambah Stok' : 'Kurangi Stok'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: AppFont.w700,
                                  color: AppPalette.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Pilih item dan masukkan jumlah stok',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE9ECEF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppPalette.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _itemPicker(items),
                    _error('item'),
                    if (widget.adjust) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _typeToggle('in', 'Tambah Stok', Icons.add_circle),
                          const SizedBox(width: 10),
                          _typeToggle(
                            'out',
                            'Kurangi Stok',
                            Icons.remove_circle,
                          ),
                        ],
                      ),
                    ],
                    _label(Icons.inventory_2_outlined, 'Kuantitas', true),
                    _input(
                      _qty,
                      'Masukkan Jumlah Stok',
                      number: true,
                      suffix: _unitSuffix(),
                    ),
                    _error('qty'),
                    if (!_isIn && _available != null && _errors['qty'] == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 5, left: 2),
                        child: Text(
                          'Stok tersedia: ${_fmt(_available!)} ${_unit ?? ''}',
                          style: TextStyle(
                            fontSize: 11,
                            color: (_parseQty(_qty.text) ?? 0) > _available!
                                ? AppPalette.danger
                                : AppPalette.muted,
                          ),
                        ),
                      ),
                    _label(
                      Icons.calendar_month_outlined,
                      _isIn ? 'Tanggal Stok Masuk' : 'Tanggal Stok Keluar',
                      true,
                    ),
                    _dateField(),
                    if (_isIn) ...[
                      _label(Icons.payments_outlined, 'Harga Beli', true),
                      _input(
                        _price,
                        'Harga',
                        number: true,
                        prefix: 'Rp ',
                        thousands: true,
                      ),
                      _error('price'),
                      const SizedBox(height: 14),
                      _expenseToggle(),
                      _error('expense'),
                      _label(
                        Icons.storefront_outlined,
                        'Supplier (Opsional)',
                        false,
                      ),
                      _input(_supplier, 'Masukkan Nama supplier'),
                      _label(
                        Icons.notes_rounded,
                        'Keterangan (Opsional)',
                        false,
                      ),
                      _input(_note, 'Tambahkan keterangan'),
                    ] else ...[
                      _label(Icons.notes_rounded, 'Alasan Stok Keluar', true),
                      _input(_note, 'Masukkan Alasan'),
                      _error('note'),
                    ],
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          foregroundColor: AppPalette.ink,
                          side: const BorderSide(color: Color(0xFFD5DAE0)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Batal',
                          style: TextStyle(fontWeight: AppFont.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          backgroundColor: _canSave
                              ? AppPalette.primary
                              : AppPalette.primary.withValues(alpha: .4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Simpan',
                                style: TextStyle(fontWeight: AppFont.w700),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemPicker(List<Map<String, dynamic>> items) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: AppPalette.primarySoft,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppPalette.primaryBorder),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _itemID,
        isExpanded: true,
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: AppPalette.primary,
        ),
        hint: const Row(
          children: [
            Icon(Icons.grid_view_rounded, size: 18, color: AppPalette.primary),
            SizedBox(width: 10),
            Text(
              'Pilih Item',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: AppFont.w600,
                color: AppPalette.primary,
              ),
            ),
          ],
        ),
        items:
            items.map((i) {
              final stock = (i['stock'] as num?)?.toDouble() ?? 0;
              return DropdownMenuItem(
                value: i['id']?.toString(),
                child: Text(
                  '${i['name']}  ·  ${_fmt(stock)} ${i['unit'] ?? ''}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: AppFont.w600,
                    color: AppPalette.ink,
                  ),
                ),
              );
            }).toList()..addAll([
              if (_isIn)
                const DropdownMenuItem(
                  value: '__new__',
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_circle_outline_rounded,
                        size: 18,
                        color: AppPalette.primary,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Tambah Item',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: AppFont.w700,
                          color: AppPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
            ]),
        onChanged: (v) {
          if (v == '__new__') {
            _addNewItem();
            return;
          }
          setState(() {
            _selectItem(v);
            _errors = {};
          });
        },
      ),
    ),
  );

  Widget? _unitSuffix() {
    final units = _units;
    if (units.isEmpty) return null;
    if (units.length == 1) {
      return Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Text(
          units.first,
          style: const TextStyle(fontSize: 13, color: AppPalette.muted),
        ),
      );
    }
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _unit,
        style: const TextStyle(fontSize: 13, color: AppPalette.ink),
        items: units
            .map((u) => DropdownMenuItem(value: u, child: Text(u)))
            .toList(),
        onChanged: (v) => setState(() => _unit = v),
      ),
    );
  }

  Widget _label(IconData icon, String text, bool required) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppPalette.ink),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: AppPalette.ink,
          ),
        ),
        if (required)
          const Text(
            '*',
            style: TextStyle(fontSize: 13, color: AppPalette.danger),
          ),
      ],
    ),
  );

  InputDecoration _decoration(String hint, {String? prefix, Widget? suffix}) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: c),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFADB5BD)),
      prefixText: prefix,
      suffixIcon: suffix,
      suffixIconConstraints: const BoxConstraints(minHeight: 0, minWidth: 0),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: border(const Color(0xFFD5DAE0)),
      enabledBorder: border(const Color(0xFFD5DAE0)),
      focusedBorder: border(AppPalette.primary),
    );
  }

  Widget _input(
    TextEditingController c,
    String hint, {
    bool number = false,
    String? prefix,
    Widget? suffix,
    bool thousands = false,
  }) => TextField(
    controller: c,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    inputFormatters: thousands ? [InventoryThousandsFormatter()] : null,
    style: const TextStyle(fontSize: 13.5, color: AppPalette.ink),
    decoration: _decoration(hint, prefix: prefix, suffix: suffix),
  );

  Widget _dateField() => InkWell(
    onTap: _pickDate,
    borderRadius: BorderRadius.circular(8),
    child: InputDecorator(
      decoration: _decoration(
        'dd/mm/yyyy hh:mm',
        suffix: const Padding(
          padding: EdgeInsets.only(right: 12),
          child: Icon(Icons.event_outlined, size: 18, color: AppPalette.muted),
        ),
      ),
      child: Text(
        DateFormat('dd/MM/yyyy  HH:mm').format(_date),
        style: const TextStyle(fontSize: 13.5, color: AppPalette.ink),
      ),
    ),
  );

  Widget _expenseToggle() {
    final kategori = context.watch<KategoriPengeluaranProvider>().kategoriList;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.edit_note_rounded,
              size: 18,
              color: AppPalette.ink,
            ),
            const SizedBox(width: 8),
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
              value: _asExpense,
              activeTrackColor: AppPalette.primary,
              onChanged: (v) => setState(() {
                _asExpense = v;
                _errors = {};
              }),
            ),
          ],
        ),
        const SizedBox(height: 6),
        IgnorePointer(
          ignoring: !_asExpense,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: _asExpense ? Colors.white : const Color(0xFFE9ECEF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFD5DAE0)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _expenseCategoryID,
                isExpanded: true,
                hint: Text(
                  kategori.isEmpty
                      ? 'Belum ada kategori pengeluaran'
                      : 'Pilih Pengeluaran',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFADB5BD),
                  ),
                ),
                items: kategori
                    .map(
                      (k) => DropdownMenuItem(
                        value: k.id,
                        child: Text(
                          k.kategori,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _expenseCategoryID = v),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _fmt(double v) => v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');

  Widget _typeToggle(String type, String label, IconData icon) {
    final selected = _type == type;
    final isIn = type == 'in';
    final fg = isIn ? const Color(0xFF1E9E4A) : AppPalette.danger;
    final bg = isIn ? const Color(0xFFD3F9E0) : const Color(0xFFFFD9DE);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _type = type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 44,
          decoration: BoxDecoration(
            color: selected ? bg : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? fg : const Color(0xFFDDE1E6),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? icon : Icons.circle_outlined,
                size: 18,
                color: selected ? fg : AppPalette.muted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w600,
                  color: selected ? fg : AppPalette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Format angka ribuan "1.250.000" saat diketik.
/// Format angka rupiah dengan titik ribuan (10.000).
class InventoryThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = NumberFormat.decimalPattern('id').format(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Popup "Stok berhasil diperbarui!".
Future<void> showInventoryStockSuccess(BuildContext context) =>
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
                'Stok berhasil diperbarui!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Data stok sudah tersimpan.',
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
