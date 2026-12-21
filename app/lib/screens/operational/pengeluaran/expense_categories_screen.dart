import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

/// Kelola Kategori pengeluaran: daftar, tambah, ubah, hapus.
class ExpenseCategoriesScreen extends StatefulWidget {
  const ExpenseCategoriesScreen({super.key});

  @override
  State<ExpenseCategoriesScreen> createState() =>
      _ExpenseCategoriesScreenState();
}

class _ExpenseCategoriesScreenState extends State<ExpenseCategoriesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context
          .read<KategoriPengeluaranProvider>()
          .fetchKategoriPengeluaran(),
    );
  }

  Future<void> _edit(BuildContext context, [Map<String, String>? cat]) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _ExpenseCategoryDialog(initial: cat?['name'] ?? ''),
    );
    if (name == null || !context.mounted) return;
    final provider = context.read<KategoriPengeluaranProvider>();
    final payload = {'kategori': name};
    final res = cat == null
        ? await provider.createKategoriPengeluaran(payload)
        : await provider.updateKategoriPengeluaran(cat['id']!, payload);

    if (!context.mounted) return;
    final ok = res['success'] == true;
    CustomToast.show(
      context,
      message: ok
          ? (cat == null ? 'Kategori ditambahkan' : 'Kategori diperbarui')
          : res['message']?.toString() ?? 'Kategori gagal disimpan',
      isError: !ok,
    );
  }

  Future<void> _delete(BuildContext context, Map<String, String> cat) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Hapus kategori?',
          style: TextStyle(fontSize: 16, fontWeight: AppFont.w700),
        ),
        content: Text('Kategori "${cat['name']}" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final provider = context.read<KategoriPengeluaranProvider>();
    final res = await provider.deleteKategoriPengeluaran(cat['id']!);

    if (!context.mounted) return;
    final ok = res['success'] == true;
    CustomToast.show(
      context,
      message: ok
          ? 'Kategori dihapus'
          : res['message']?.toString() ?? 'Kategori gagal dihapus',
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = [
      for (final k in context.watch<KategoriPengeluaranProvider>().kategoriList)
        {'id': k.id, 'name': k.kategori},
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left, size: 30),
          color: AppPalette.ink,
        ),
        title: const Text(
          'Kelola Kategori',
          style: TextStyle(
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
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 12,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: SizedBox(
            height: 46,
            child: FilledButton.icon(
              onPressed: () => _edit(context),
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text(
                'Tambah Kategori',
                style: TextStyle(fontSize: 14, fontWeight: AppFont.w700),
              ),
            ),
          ),
        ),
      ),
      body: categories.isEmpty
          ? const Center(
              child: Text(
                'Belum ada kategori',
                style: TextStyle(fontSize: 13, color: AppPalette.muted),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final cat = categories[i];
                return Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          cat['name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w600,
                            color: Color(0xFF1F2933),
                          ),
                        ),
                      ),
                      _iconButton(
                        Icons.edit_outlined,
                        'Ubah',
                        () => _edit(context, cat),
                      ),
                      const SizedBox(width: 8),
                      _iconButton(
                        Icons.delete_outline_rounded,
                        'Hapus',
                        () => _delete(context, cat),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _iconButton(IconData icon, String tip, VoidCallback onTap) =>
      IconButton(
        tooltip: tip,
        onPressed: onTap,
        style: IconButton.styleFrom(
          fixedSize: const Size(40, 40),
          backgroundColor: const Color(0xFFF1F3F5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: Icon(icon, size: 20, color: AppPalette.ink),
      );
}

class _ExpenseCategoryDialog extends StatefulWidget {
  const _ExpenseCategoryDialog({required this.initial});
  final String initial;

  @override
  State<_ExpenseCategoryDialog> createState() => _ExpenseCategoryDialogState();
}

class _ExpenseCategoryDialogState extends State<_ExpenseCategoryDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial.isNotEmpty;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    editing ? 'Ubah Kategori' : 'Tambah Kategori',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF1F2933),
                    ),
                  ),
                ),
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE9ECEF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close_rounded, size: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Nama Kategori',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: AppFont.w600,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => _save(),
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Masukkan nama kategori',
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFFADB5BD),
                ),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFD5DAE0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppPalette.primary),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: AppPalette.primary),
                  ),
                ),
                TextButton(
                  onPressed: _save,
                  child: const Text(
                    'Simpan',
                    style: TextStyle(
                      color: AppPalette.primary,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
