import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/item_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/custom_toast.dart';
import '../../../data/models/item_model.dart';
import './widgets/modal_add_item.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/item_image_assignment.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';

class ItemListScreen extends StatefulWidget {
  const ItemListScreen({super.key});

  @override
  State<ItemListScreen> createState() => _ItemListScreenState();
}

class _ItemListScreenState extends State<ItemListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ItemProvider>().fetchItems();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ItemProvider>();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAccess('item', 'create');
    final canUpdate = auth.canAccess('item', 'update');
    final canDelete = auth.canAccess('item', 'delete');
    final items = provider.items;
    final itemPaths = assignItemImagePaths(items);
    final activeCount = items.where((e) => e.status == 1).length;

    return ManagementScaffold(
      title: 'Item Satuan',
      subtitle: '${items.length} item  •  $activeCount aktif',
      light: true,
      actionLabel: canCreate ? 'Tambah Item' : null,
      onAction: canCreate ? () => _showModalForm() : null,
      body: LayoutBuilder(
        builder: (context, constraints) => RefreshIndicator(
          onRefresh: () => provider.fetchItems(),
          color: AppPalette.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            children: [
              if (provider.isLoading && items.isEmpty)
                const ManagementListSkeleton(showSearch: false, itemCount: 5)
              else if (items.isEmpty)
                SizedBox(
                  height: constraints.maxHeight - 30,
                  child: const Center(
                    child: ManagementEmpty(
                      icon: Icons.checkroom_rounded,
                      message: 'Belum ada data item',
                    ),
                  ),
                )
              else
                ManagementCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < items.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            indent: 68,
                            color: managementBorder,
                          ),
                        _buildItemCard(
                          items[i],
                          imagePath: itemPaths[items[i].id],
                          canUpdate: canUpdate,
                          canDelete: canDelete,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard(
    ItemLaundry item, {
    String? imagePath,
    required bool canUpdate,
    required bool canDelete,
  }) {
    final bool isActive = item.status == 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive
                  ? AppPalette.primarySoft
                  : const Color(0xFFF1F3F6),
              shape: BoxShape.circle,
            ),
            child: imagePath == null
                ? Text(
                    item.nama.isEmpty ? '?' : item.nama[0].toUpperCase(),
                    style: TextStyle(
                      fontWeight: AppFont.w900,
                      color: isActive ? AppPalette.primary : AppPalette.muted,
                    ),
                  )
                : AppAssetImage(
                    imagePath,
                    width: 26,
                    height: 26,
                    fit: BoxFit.contain,
                    errorWidget: Text(
                      item.nama.isEmpty ? '?' : item.nama[0].toUpperCase(),
                      style: TextStyle(
                        fontWeight: AppFont.w900,
                        color: isActive ? AppPalette.primary : AppPalette.muted,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              item.nama,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: AppFont.w700,
                color: isActive ? AppPalette.ink : AppPalette.muted,
              ),
            ),
          ),
          if (!isActive)
            const ManagementStatusPill(label: 'Nonaktif', active: false),
          ManagementActionMenu(
            onEdit: canUpdate ? () => _showModalForm(existing: item) : null,
            onDelete: canDelete ? () => _confirmDelete(item.id) : null,
          ),
        ],
      ),
    );
  }

  void _showModalForm({ItemLaundry? existing}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ModalAddItem(existing: existing),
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
          "Hapus Item?",
          style: TextStyle(fontWeight: AppFont.w700),
        ),
        content: const Text(
          "Item yang sudah memiliki riwayat transaksi tidak dapat dihapus, disarankan non-aktifkan saja.",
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
              final provider = scaffoldContext.read<ItemProvider>();
              Navigator.pop(dialogContext);
              final res = await provider.deleteItem(id);
              if (!mounted) return;
              if (res['success']) {
                CustomToast.show(context, message: "Item berhasil dihapus");
              } else {
                CustomToast.show(
                  context,
                  message: res['message'],
                  isError: true,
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
