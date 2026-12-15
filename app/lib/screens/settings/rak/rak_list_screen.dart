import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import 'package:provider/provider.dart';

class Rak {
  final String id;
  final String nama;
  final String keterangan;
  final bool aktif;

  Rak.fromJson(Map<String, dynamic> json)
    : id = json['id']?.toString() ?? '',
      nama = json['nama']?.toString() ?? '',
      keterangan = json['keterangan']?.toString() ?? '',
      aktif = json['status'] == 1;
}

class RakListScreen extends StatefulWidget {
  const RakListScreen({super.key});

  @override
  State<RakListScreen> createState() => _RakListScreenState();
}

class _RakListScreenState extends State<RakListScreen> {
  List<Rak> _items = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    String? error;
    List<Rak>? items;
    try {
      final response = await ApiClient.get('/raks', token: AuthStorage.token);
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == true) {
        items = [for (final e in body['data'] ?? []) Rak.fromJson(e)];
      } else {
        error = body['message']?.toString() ?? 'Gagal memuat data rak';
      }
    } catch (e) {
      debugPrint('Error fetch rak: $e');
      error = 'Gagal memuat data rak';
    }
    if (!mounted) return;
    setState(() {
      _items = items ?? _items;
      _error = error;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAccess('layanan', 'create');
    final canUpdate = auth.canAccess('layanan', 'update');
    final canDelete = auth.canAccess('layanan', 'delete');

    return ManagementScaffold(
      light: true,
      title: 'Rak Penyimpanan',
      subtitle: '${_items.length} rak terdaftar',
      actionLabel: canCreate ? 'Tambah Rak' : null,
      onAction: canCreate ? () => _openForm() : null,
      body: RefreshIndicator(
        onRefresh: _fetch,
        color: AppPalette.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          children: [
            if (_isLoading)
              const ManagementListSkeleton(showSearch: false, itemCount: 4)
            else if (_items.isEmpty)
              _RakEmpty(message: _error ?? 'Belum ada data rak')
            else
              for (final item in _items)
                ManagementCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                  child: Row(
                    children: [
                      ManagementIconTile(
                        icon: Icons.shelves,
                        active: item.aktif,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.nama,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: AppFont.w800,
                                color: AppPalette.ink,
                              ),
                            ),
                            if (item.keterangan.isNotEmpty)
                              Text(
                                item.keterangan,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!item.aktif)
                        const ManagementStatusPill(
                          label: 'Nonaktif',
                          active: false,
                        ),
                      ManagementActionMenu(
                        onEdit: canUpdate ? () => _openForm(item) : null,
                        onDelete: canDelete ? () => _confirmDelete(item) : null,
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _openForm([Rak? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RakFormDialog(existing: existing),
    );
    if (saved == true) await _fetch();
  }

  Future<void> _confirmDelete(Rak item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Rak?'),
        content: Text('"${item.nama}" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    var success = false;
    var message = 'Terjadi kesalahan sistem';
    try {
      final response = await ApiClient.delete(
        '/raks/${item.id}',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body);
      success = body['status'] == true;
      message = body['message']?.toString() ?? message;
    } catch (e) {
      debugPrint('Error delete rak: $e');
    }
    if (!mounted) return;
    CustomToast.show(context, message: message, isError: !success);
    if (success) await _fetch();
  }
}

class _RakFormDialog extends StatefulWidget {
  final Rak? existing;

  const _RakFormDialog({this.existing});

  @override
  State<_RakFormDialog> createState() => _RakFormDialogState();
}

class _RakFormDialogState extends State<_RakFormDialog> {
  late final _nama = TextEditingController(text: widget.existing?.nama ?? '');
  late final _keterangan = TextEditingController(
    text: widget.existing?.keterangan,
  );
  late bool _aktif = widget.existing?.aktif ?? true;
  bool _isSaving = false;

  @override
  void dispose() {
    _nama.dispose();
    _keterangan.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nama.text.trim().isEmpty) {
      CustomToast.show(context, message: 'Nama rak wajib diisi', isError: true);
      return;
    }
    setState(() => _isSaving = true);

    final payload = {
      'nama': _nama.text.trim(),
      'keterangan': _keterangan.text.trim(),
      'status': _aktif ? 1 : 0,
    };
    var success = false;
    var message = 'Terjadi kesalahan sistem';
    try {
      final existing = widget.existing;
      final response = existing == null
          ? await ApiClient.post(
              '/raks',
              body: payload,
              token: AuthStorage.token,
            )
          : await ApiClient.put(
              '/raks/${existing.id}',
              body: payload,
              token: AuthStorage.token,
            );
      final body = jsonDecode(response.body);
      success = body['status'] == true;
      message = body['message']?.toString() ?? message;
    } catch (e) {
      debugPrint('Error save rak: $e');
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    CustomToast.show(context, message: message, isError: !success);
    if (success) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return ManagementDialog(
      title: widget.existing == null ? 'Tambah Rak' : 'Edit Rak',
      children: [
        ManagementTextField(
          controller: _nama,
          label: 'Nama rak',
          hint: 'Contoh: 1, 2, atau A',
        ),
        const SizedBox(height: 14),
        ManagementTextField(
          controller: _keterangan,
          label: 'Keterangan (opsional)',
          hint: 'Contoh: Dekat meja kasir',
        ),
        if (widget.existing != null) ...[
          const SizedBox(height: 14),
          ManagementSwitchRow(
            value: _aktif,
            onChanged: (v) => setState(() => _aktif = v),
          ),
        ],
        const SizedBox(height: 22),
        ManagementButton(label: 'Simpan', loading: _isSaving, onPressed: _save),
      ],
    );
  }
}

/// Tampilan kosong untuk daftar rak, memakai maskot rak kosong.
class _RakEmpty extends StatelessWidget {
  final String message;
  const _RakEmpty({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Center(
        child: Column(
          children: [
            AppAssetImage(
              MascotAssets.emptyRak,
              width: 160,
              height: 160,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              style: const TextStyle(
                color: AppPalette.muted,
                fontWeight: AppFont.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
