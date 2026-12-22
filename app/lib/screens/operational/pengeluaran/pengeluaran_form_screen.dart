import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/pengeluaran_model.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:piposmart_pro/providers/pengeluaran_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_filter_parts.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/rupiah_input_formatter.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'expense_categories_screen.dart';

/// Tambah / Edit Pengeluaran (desain Piposmart Pro).
class PengeluaranFormScreen extends StatefulWidget {
  final Pengeluaran? item;

  const PengeluaranFormScreen({super.key, this.item});

  @override
  State<PengeluaranFormScreen> createState() => _PengeluaranFormScreenState();
}

const expensePaymentMethods = <(String, IconData)>[
  ('Cash', Icons.payments_outlined),
  ('Transfer Bank', Icons.account_balance_outlined),
  ('E-wallet', Icons.account_balance_wallet_outlined),
  ('QRIS', Icons.qr_code_2_rounded),
];
const _expenseUnits = ['Kilogram', 'Gram', 'Liter', 'Pcs', 'Satuan', 'Orang'];

class _PengeluaranFormScreenState extends State<PengeluaranFormScreen> {
  static const double _maxExpenseAmount = 999999999;
  final _nameController = TextEditingController();
  final _totalController = TextEditingController();
  final _ketController = TextEditingController();
  final _qtyController = TextEditingController();
  final _otherMethodController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String? _kategoriId;
  DateTime _date = DateTime.now();
  String? _method;
  bool _otherMethod = false;
  String? _unit;
  bool _isSaving = false;
  File? _image;
  String? _existingImageUrl;
  Map<String, String> _errors = {};

  bool get isEditMode => widget.item != null;
  bool get _isPayrollLocked => widget.item?.isPayrollSource == true;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item != null) {
      _kategoriId = item.kategoriId;
      _date = item.tanggal.toLocal();
      _nameController.text = item.nama;
      _totalController.text = CurrencyFormatter.formatToRupiah(item.total);
      if (item.judul.trim().isNotEmpty) _ketController.text = item.keterangan;
      if (item.kuantitas > 0) {
        _qtyController.text = _fmtQty(item.kuantitas);
      }
      _unit = item.satuan.isEmpty ? null : item.satuan;
      if (item.metodeBayar.isNotEmpty) {
        if (expensePaymentMethods.any((m) => m.$1 == item.metodeBayar)) {
          _method = item.metodeBayar;
        } else {
          _otherMethod = true;
          _otherMethodController.text = item.metodeBayar;
        }
      }
      if (item.bukti.isNotEmpty) {
        _existingImageUrl = ApiClient.resolveUploadUrl(item.bukti.first);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<KategoriPengeluaranProvider>().fetchKategoriPengeluaran();
    });
  }

  @override
  void dispose() {
    for (final c in [
      _nameController,
      _totalController,
      _ketController,
      _qtyController,
      _otherMethodController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmtQty(double v) => v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toString().replaceAll('.', ',');

  String get _methodValue =>
      _otherMethod ? _otherMethodController.text.trim() : (_method ?? '');

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      builder: inventoryPickerTheme,
      initialDate: _date,
      firstDate: DateTime(2020),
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

  Future<void> _choosePhoto() async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Foto',
                style: TextStyle(fontSize: 15, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _photoSource(
                    ctx,
                    Icons.photo_camera_outlined,
                    'Kamera',
                    ImageSource.camera,
                  ),
                  _photoSource(
                    ctx,
                    Icons.photo_library_outlined,
                    'Galeri',
                    ImageSource.gallery,
                  ),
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
      ),
    );
    if (source == null) return;
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 80);
      if (file != null && mounted) {
        setState(() {
          _image = File(file.path);
          _existingImageUrl = null;
        });
      }
    } catch (_) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal mengambil gambar',
          isError: true,
        );
      }
    }
  }

  Widget _photoSource(
    BuildContext ctx,
    IconData icon,
    String label,
    ImageSource source,
  ) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () => Navigator.pop(ctx, source),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        children: [
          Icon(icon, size: 34, color: AppPalette.ink),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12.5)),
        ],
      ),
    ),
  );

  Future<void> _save() async {
    final total = CurrencyFormatter.parseRupiahToDouble(_totalController.text);
    final errors = <String, String>{};
    if (_kategoriId == null) errors['kategori'] = 'Pilih kategori pengeluaran';
    if (_nameController.text.trim().isEmpty) {
      errors['name'] = 'Nama pengeluaran wajib diisi';
    }
    if (total <= 0) errors['total'] = 'Biaya pengeluaran wajib diisi';
    if (total > _maxExpenseAmount) {
      errors['total'] = 'Maksimal Rp 999.999.999';
    }
    if (_methodValue.isEmpty) errors['method'] = 'Pilih metode pembayaran';
    final qty = double.tryParse(
      _qtyController.text.replaceAll(',', '.').trim(),
    );
    if (_qtyController.text.trim().isNotEmpty && (qty == null || qty <= 0)) {
      errors['qty'] = 'Kuantitas tidak valid';
    }
    if (qty != null && qty > 0 && _unit == null) {
      errors['qty'] = 'Pilih satuan';
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();
    final provider = context.read<PengeluaranProvider>();
    final name = _nameController.text.trim();
    final note = _ketController.text.trim();
    final tanggal = DateFormat('yyyy-MM-dd HH:mm').format(_date);
    final images = _image != null ? [_image!] : <File>[];
    final res = isEditMode
        ? await provider.updateExpense(
            id: widget.item!.id,
            kategoriId: _kategoriId!,
            total: total,
            keterangan: note.isEmpty ? name : note,
            tanggal: tanggal,
            images: images,
            judul: name,
            metodeBayar: _methodValue,
            kuantitas: qty,
            satuan: qty != null && qty > 0 ? (_unit ?? '') : '',
          )
        : await provider.createExpense(
            kategoriId: _kategoriId!,
            total: total,
            keterangan: note.isEmpty ? name : note,
            tanggal: tanggal,
            images: images,
            judul: name,
            metodeBayar: _methodValue,
            kuantitas: qty,
            satuan: qty != null && qty > 0 ? (_unit ?? '') : '',
          );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (res['success'] == true) {
      CustomToast.show(
        context,
        message: isEditMode ? 'Pengeluaran diperbarui' : 'Pengeluaran disimpan',
      );
      Navigator.pop(context, true);
    } else {
      CustomToast.show(
        context,
        message: res['message']?.toString() ?? 'Gagal menyimpan',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isPayrollLocked) {
      return AppScaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            "Pengeluaran Terkunci",
            style: TextStyle(
              color: Colors.black,
              fontSize: 16,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    color: AppPalette.primary,
                    size: 44,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Tidak bisa diedit dari Pengeluaran',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: AppFont.w900,
                    color: Color(0xFF241815),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Data ini dibuat otomatis dari menu Penggajian. Jika perlu perubahan, buka dan ubah dari menu Penggajian.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Color(0xFF8D7F78),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/pegawai-gaji'),
                    icon: const Icon(Icons.payments_rounded, size: 18),
                    label: const Text(
                      'Buka Penggajian',
                      style: TextStyle(fontWeight: AppFont.w900),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final kategoriList = context
        .watch<KategoriPengeluaranProvider>()
        .kategoriList;
    final hasKategori = kategoriList.any((k) => k.id == _kategoriId);
    return AppScaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
          color: AppPalette.ink,
        ),
        title: Text(
          isEditMode ? 'Edit Pengeluaran' : 'Tambah Pengeluaran',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          color: Colors.white,
          child: SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: _isSaving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Simpan',
                      style: TextStyle(fontSize: 15, fontWeight: AppFont.w700),
                    ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _heroTotal(),
          const SizedBox(height: 14),
          _formSection('Detail', Icons.receipt_long_rounded, [
            _label('Kategori', required: true),
            _dropdownBox(
              value: hasKategori ? _kategoriId : null,
              hint: 'Pilih Kategori',
              items: [
                for (final k in kategoriList)
                  DropdownMenuItem(value: k.id, child: Text(k.kategori)),
                const DropdownMenuItem(
                  value: '__manage__',
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_circle_outline_rounded,
                        size: 18,
                        color: AppPalette.primary,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Kelola Kategori',
                        style: TextStyle(
                          color: AppPalette.primary,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: (v) async {
                if (v == '__manage__') {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ExpenseCategoriesScreen(),
                    ),
                  );
                  return;
                }
                setState(() {
                  _kategoriId = v;
                  _errors.remove('kategori');
                });
              },
            ),
            _error('kategori'),
            _label('Pengeluaran', required: true),
            _textField(
              _nameController,
              'Nama Pengeluaran',
              icon: Icons.shopping_bag_outlined,
              error: 'name',
            ),
            _error('name'),
            _label('Tanggal Pengeluaran', required: true),
            _tapField(
              icon: Icons.calendar_month_outlined,
              text: DateFormat('dd/MM/yyyy  HH:mm').format(_date),
              onTap: _pickDate,
            ),
          ]),
          const SizedBox(height: 12),
          _formSection('Biaya & Pembayaran', Icons.payments_rounded, [
            _label('Biaya Pengeluaran', required: true),
            _textField(
              _totalController,
              '100.000',
              prefix: 'Rp',
              number: true,
              rupiah: true,
              error: 'total',
            ),
            _error('total'),
            _label('Metode Pembayaran', required: true),
            _dropdownBox(
              value: _otherMethod ? '__other__' : _method,
              hint: 'Pilih metode pembayaran',
              icon: Icons.account_balance_wallet_outlined,
              items: [
                for (final m in expensePaymentMethods)
                  DropdownMenuItem(
                    value: m.$1,
                    child: Row(
                      children: [
                        Icon(m.$2, size: 18, color: AppPalette.primary),
                        const SizedBox(width: 10),
                        Text(m.$1),
                      ],
                    ),
                  ),
                const DropdownMenuItem(
                  value: '__other__',
                  child: Row(
                    children: [
                      Icon(
                        Icons.more_horiz_rounded,
                        size: 18,
                        color: AppPalette.primary,
                      ),
                      SizedBox(width: 10),
                      Text('Lainnya'),
                    ],
                  ),
                ),
              ],
              onChanged: (v) => setState(() {
                _otherMethod = v == '__other__';
                _method = _otherMethod ? null : v;
                _errors.remove('method');
              }),
            ),
            if (_otherMethod) ...[
              const SizedBox(height: 8),
              _textField(
                _otherMethodController,
                'Tulis metode pembayaran',
                icon: Icons.edit_outlined,
                error: 'method',
              ),
            ],
            _error('method'),
          ]),
          const SizedBox(height: 12),
          _formSection('Keterangan & Kuantitas', Icons.edit_note_rounded, [
            _label('Keterangan'),
            _textField(
              _ketController,
              'Masukkan Keterangan Pengeluaran',
              icon: Icons.notes_rounded,
              maxLines: 3,
            ),
            _label('Kuantitas (Opsional)'),
            Row(
              children: [
                Expanded(
                  child: _textField(
                    _qtyController,
                    'Jumlah',
                    icon: Icons.inventory_2_outlined,
                    number: true,
                    decimal: true,
                    error: 'qty',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _dropdownBox(
                    value: _unit,
                    hint: 'Satuan',
                    icon: Icons.straighten_rounded,
                    items: [
                      for (final u in {..._expenseUnits, ?_unit})
                        DropdownMenuItem(value: u, child: Text(u)),
                    ],
                    onChanged: (v) => setState(() {
                      _unit = v;
                      _errors.remove('qty');
                    }),
                  ),
                ),
              ],
            ),
            _error('qty'),
          ]),
          const SizedBox(height: 12),
          _formSection('Lampiran', Icons.photo_camera_back_rounded, [
            _label('Upload Foto Pengeluaran (Opsional)'),
            _photoBox(),
          ]),
        ],
      ),
    );
  }

  Widget _heroTotal() {
    return ListenableBuilder(
      listenable: _totalController,
      builder: (context, _) {
        final raw = _totalController.text.trim();
        final amount = raw.isEmpty
            ? 'Rp 0'
            : (raw.startsWith('Rp') ? raw : 'Rp $raw');
        return Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE0455F), Color(0xFFC8193A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFC8193A).withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Watermark ikon, sama seperti kartu ringkasan di laporan.
              // Area icon sampai ke tepi kartu (melewati padding), supaya tidak terpotong.
              Positioned(
                top: -18,
                bottom: -18,
                left: -18,
                right: -18,
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 28),
                      child: Opacity(
                        opacity: 0.1,
                        child: Icon(
                          Icons.receipt_long_rounded,
                          size: 84,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEditMode ? 'Total pengeluaran' : 'Total pengeluaran baru',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      amount,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: AppFont.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _formSection(String title, IconData icon, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: AppPalette.primary),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 14,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _label(String text, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text.rich(
      TextSpan(
        text: text,
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: AppPalette.danger),
            ),
        ],
      ),
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: AppFont.w600,
        color: AppPalette.ink,
      ),
    ),
  );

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

  BoxDecoration _boxDecoration(bool hasError) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(
      color: hasError ? AppPalette.danger : const Color(0xFFE3E6EA),
    ),
  );

  Widget _textField(
    TextEditingController controller,
    String hint, {
    IconData? icon,
    String? prefix,
    bool number = false,
    bool decimal = false,
    bool rupiah = false,
    int maxLines = 1,
    String? error,
  }) => Container(
    decoration: _boxDecoration(error != null && _errors[error] != null),
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      minLines: 1,
      keyboardType: number
          ? TextInputType.numberWithOptions(decimal: decimal)
          : TextInputType.text,
      textCapitalization: number
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      inputFormatters: rupiah
          ? [RupiahThousandsInputFormatter()]
          : decimal
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))]
          : null,
      onChanged: (_) {
        if (error != null && _errors.containsKey(error)) {
          setState(() => _errors.remove(error));
        }
      },
      style: const TextStyle(fontSize: 13.5, color: AppPalette.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFADB5BD)),
        // Border & warna sudah digambar _boxDecoration. Tema menambah garis
        // kedua dan fill putih yang memotong sudut border kotak.
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        prefixIcon: icon != null && prefix != null
            ? Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: AppPalette.muted),
                    const SizedBox(width: 8),
                    Text(
                      prefix,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: AppFont.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                  ],
                ),
              )
            : icon != null
            ? Icon(icon, size: 19, color: AppPalette.muted)
            : prefix != null
            ? Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Text(
                  prefix,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: AppFont.w700,
                    color: AppPalette.ink,
                  ),
                ),
              )
            : null,
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
      ),
    ),
  );

  Widget _tapField({
    required IconData icon,
    required String text,
    required VoidCallback onTap,
  }) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: _boxDecoration(false),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppPalette.muted),
            const SizedBox(width: 10),
            Text(
              text,
              style: const TextStyle(fontSize: 13.5, color: AppPalette.ink),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dropdownBox({
    required String? value,
    required String hint,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    IconData? icon,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: _boxDecoration(false),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(10),
        icon: const Icon(Icons.keyboard_arrow_down_rounded),
        hint: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: AppPalette.muted),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                hint,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFFADB5BD)),
              ),
            ),
          ],
        ),
        style: const TextStyle(fontSize: 13.5, color: AppPalette.ink),
        items: items,
        onChanged: onChanged,
      ),
    ),
  );

  Widget _photoBox() {
    final hasPhoto = _image != null || _existingImageUrl != null;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _choosePhoto,
      child: Container(
        width: double.infinity,
        height: hasPhoto ? 220 : 130,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppPalette.primary.withValues(alpha: 0.6),
            style: BorderStyle.solid,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: hasPhoto
            ? Stack(
                fit: StackFit.expand,
                children: [
                  _image != null
                      ? Image.file(_image!, fit: BoxFit.cover)
                      : AppCachedNetworkImage(
                          imageUrl: _existingImageUrl!,
                          fit: BoxFit.cover,
                        ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.white,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        onPressed: () => setState(() {
                          _image = null;
                          _existingImageUrl = null;
                        }),
                        icon: const Icon(Icons.close_rounded),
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
                    size: 32,
                    color: AppPalette.primary,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Unggah Foto disini',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: AppFont.w600,
                      color: AppPalette.ink,
                    ),
                  ),
                  Text(
                    'Jelajahi',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppPalette.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: AppPalette.primary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
