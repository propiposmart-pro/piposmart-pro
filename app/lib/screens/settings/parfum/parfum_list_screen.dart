import 'package:piposmart_pro/shared/widgets/management_ui.dart';
// ignore_for_file: use_build_context_synchronously

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';

import '../../../providers/parfum_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/custom_toast.dart';
import '../../../data/models/parfum_model.dart';
import './widgets/modal_add_parfum.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class ParfumListScreen extends StatefulWidget {
  const ParfumListScreen({super.key});

  @override
  State<ParfumListScreen> createState() => _ParfumListScreenState();
}

class _ParfumListScreenState extends State<ParfumListScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  int _filter = 0; // 0 semua, 1 tersedia, 2 nonaktif
  String? _togglingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ParfumProvider>().fetchParfums();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleStatus(Parfum item, bool value) async {
    if (_togglingId != null) return;
    HapticFeedback.selectionClick();
    setState(() => _togglingId = item.id);
    final res = await context.read<ParfumProvider>().saveParfum(
      nama: item.nama,
      id: item.id,
      status: value ? 1 : 0,
    );
    if (!mounted) return;
    setState(() => _togglingId = null);
    if (res['success'] != true) {
      CustomToast.show(context, message: res['message'], isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ParfumProvider>();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAccess('parfum', 'create');
    final canUpdate = auth.canAccess('parfum', 'update');
    final canDelete = auth.canAccess('parfum', 'delete');

    final all = provider.parfums;
    final query = _query.trim().toLowerCase();
    final items = all
        .where(
          (e) =>
              e.nama.toLowerCase().contains(query) &&
              (_filter == 0 || (e.status == 1) == (_filter == 1)),
        )
        .toList();

    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: const Text(
          'Parfum',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 20,
            fontWeight: AppFont.w800,
          ),
        ),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      bottomNavigationBar: canCreate
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: ManagementButton(
                  label: 'Tambah Parfum',
                  onPressed: () => _showModalForm(),
                ),
              ),
            )
          : null,
      body: LayoutBuilder(
        builder: (context, constraints) => RefreshIndicator(
          onRefresh: () => provider.fetchParfums(),
          color: AppPalette.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
            children: [
              AppSearchField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                hintText: 'Cari aroma',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _buildFilterChip('Semua', 0),
                  _buildFilterChip('Tersedia', 1),
                  _buildFilterChip('Nonaktif', 2),
                ],
              ),
              const SizedBox(height: 8),
              if (provider.isLoading && all.isEmpty)
                const ManagementListSkeleton(showSearch: false, itemCount: 5)
              else if (items.isEmpty)
                SizedBox(
                  height: constraints.maxHeight - 36,
                  child: EmptyStateWidget(
                    imagePath: MascotAssets.emptyParfum,
                    imageWidth: 200,
                    message: all.isEmpty
                        ? 'Belum ada data parfum'
                        : 'Aroma tidak ditemukan',
                  ),
                )
              else
                for (final item in items)
                  _buildParfumRow(
                    item,
                    canUpdate: canUpdate,
                    canDelete: canDelete,
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, int index) {
    final bool selected = _filter == index;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = index),
        showCheckmark: false,
        backgroundColor: Colors.white,
        selectedColor: AppPalette.primarySoft,
        shape: const StadiumBorder(),
        side: BorderSide(
          color: selected ? AppPalette.primary : managementBorder,
        ),
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: AppFont.w700,
          color: selected ? AppPalette.primary : AppPalette.muted,
        ),
      ),
    );
  }

  Widget _buildParfumRow(
    Parfum item, {
    required bool canUpdate,
    required bool canDelete,
  }) {
    final bool isActive = item.status == 1;

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: managementBorder)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: isActive
                  ? const LinearGradient(
                      colors: AppPalette.heroGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: isActive ? null : const Color(0xFFF1F3F6),
            ),
            child: Icon(
              Icons.water_drop_rounded,
              size: 20,
              color: isActive ? Colors.white : AppPalette.muted,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.nama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: AppFont.w700,
                    color: isActive ? AppPalette.ink : AppPalette.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isActive ? 'Tersedia' : 'Nonaktif',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          if (_togglingId == item.id)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: 20,
                height: 20,
                child: AppCircularLoader(
                  strokeWidth: 2,
                  color: AppPalette.primary,
                ),
              ),
            )
          else
            Switch(
              value: isActive,
              onChanged: canUpdate ? (v) => _toggleStatus(item, v) : null,
              activeThumbColor: Colors.white,
              activeTrackColor: AppPalette.primary,
            ),
          ManagementActionMenu(
            onEdit: canUpdate ? () => _showModalForm(existing: item) : null,
            onDelete: canDelete ? () => _confirmDelete(item.id) : null,
          ),
        ],
      ),
    );
  }

  void _showModalForm({Parfum? existing}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ModalAddParfum(existing: existing),
    );
  }

  void _confirmDelete(String id) {
    HapticFeedback.heavyImpact();
    final scaffoldContext = context;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          "Hapus Parfum?",
          style: TextStyle(fontWeight: AppFont.w700),
        ),
        content: const Text(
          "Parfum yang sedang digunakan dalam transaksi aktif tidak dapat dihapus.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              "BATAL",
              style: TextStyle(color: Colors.grey, fontWeight: AppFont.w700),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final parfumProvider = scaffoldContext.read<ParfumProvider>();
              Navigator.pop(dialogContext);
              final res = await parfumProvider.deleteParfum(id);
              if (!mounted) return;
              if (!res['success']) {
                CustomToast.show(
                  scaffoldContext,
                  message: res['message'],
                  isError: true,
                );
              } else {
                CustomToast.show(
                  scaffoldContext,
                  message: "Parfum berhasil dihapus",
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              "HAPUS",
              style: TextStyle(color: Colors.white, fontWeight: AppFont.w700),
            ),
          ),
        ],
      ),
    );
  }
}
