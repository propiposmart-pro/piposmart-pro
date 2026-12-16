import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';
import 'package:piposmart_pro/core/utils/layanan_icon_resolver.dart';
import 'package:provider/provider.dart';
import '../../../../data/models/item_model.dart';
import '../../../../shared/widgets/custom_toast.dart';
import '../../../../providers/transaction_provider.dart';
import '../../../../providers/item_provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';

class ItemSelectionPage extends StatefulWidget {
  final String? serviceName;

  const ItemSelectionPage({super.key, this.serviceName});

  @override
  State<ItemSelectionPage> createState() => _ItemSelectionPageState();
}

class _ItemSelectionPageState extends State<ItemSelectionPage> {
  static const _primary = AppPalette.primary;
  static const _bg = Color(0xFFF5F6F9);
  static const _card = Colors.white;
  static const _textDark = Color(0xFF1F2937);
  static const _textMuted = Color(0xFF6B7280);

  final TextEditingController _searchController = TextEditingController();
  List<ItemLaundry> _allItems = [];
  List<ItemLaundry> _filteredItems = [];
  Set<String> _selectedItems = {};
  bool _isLoading = false;
  bool get _isServiceScoped => widget.serviceName != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadItems();
    });
  }

  Future<void> _loadItems() async {
    setState(() => _isLoading = true);
    final itemProvider = context.read<ItemProvider>();
    await itemProvider.fetchItems();
    if (mounted) {
      final trxProvider = context.read<TransactionProvider>();
      setState(() {
        _allItems = itemProvider.activeItems;
        _assignItemPaths();
        _filteredItems = _allItems;
        final selectedItems = _isServiceScoped
            ? trxProvider.getOptionalItemsForService(widget.serviceName!)
            : trxProvider.globalOptionalItems;
        _selectedItems = Set.from(selectedItems.map((e) => e.id));
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterItems(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredItems = _allItems;
      } else {
        _filteredItems = _allItems
            .where(
              (item) => item.nama.toLowerCase().contains(query.toLowerCase()),
            )
            .toList();
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      bool isAllFilteredSelected = _filteredItems.every(
        (item) => _selectedItems.contains(item.id),
      );
      if (isAllFilteredSelected) {
        for (var item in _filteredItems) {
          _selectedItems.remove(item.id);
        }
      } else {
        for (var item in _filteredItems) {
          _selectedItems.add(item.id);
        }
      }
    });
  }

  void _toggleItem(ItemLaundry item) {
    setState(() {
      if (_selectedItems.contains(item.id)) {
        _selectedItems.remove(item.id);
      } else {
        _selectedItems.add(item.id);
      }
    });
  }

  void _saveSelection() {
    final trxProvider = context.read<TransactionProvider>();
    if (_isServiceScoped) {
      final existingById = {
        for (final item in trxProvider.getOptionalItemsForService(
          widget.serviceName!,
        ))
          item.id: item,
      };
      trxProvider.setOptionalItemsForService(
        widget.serviceName!,
        _allItems
            .where((item) => _selectedItems.contains(item.id))
            .map(
              (item) => {
                'id': item.id,
                'name': item.nama,
                'qty': existingById[item.id]?.qty ?? 1,
                'keterangan': existingById[item.id]?.keterangan ?? '',
              },
            )
            .toList(),
      );
    } else {
      trxProvider.replaceGlobalOptionalItemSelection(
        _allItems
            .where((item) => _selectedItems.contains(item.id))
            .map((item) => {'id': item.id, 'name': item.nama})
            .toList(),
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bool isAllSelected =
        _filteredItems.isNotEmpty &&
        _filteredItems.every((item) => _selectedItems.contains(item.id));
    final selectedCount = _selectedItems.length;

    return AppScaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _card,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isServiceScoped ? widget.serviceName! : "Pilih Item Cuci",
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
        centerTitle: true,
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: _bg,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _saveSelection,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                selectedCount > 0 ? "Simpan $selectedCount Item" : "Simpan",
                style: const TextStyle(fontWeight: AppFont.w800, fontSize: 15),
              ),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const ManagementListSkeleton(showSearch: false, itemCount: 6)
          : Column(
              children: [
                _buildTopPanel(isAllSelected, selectedCount),
                Expanded(
                  child: _filteredItems.isEmpty
                      ? _buildEmptyState()
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                          itemCount: _filteredItems.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 1,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 5.4,
                              ),
                          itemBuilder: (context, index) {
                            final item = _filteredItems[index];
                            final isSelected = _selectedItems.contains(item.id);
                            return _buildItemCard(item, isSelected);
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildTopPanel(bool isAllSelected, int selectedCount) {
    return Container(
      color: _bg,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      "$selectedCount",
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.1,
                        fontWeight: AppFont.w900,
                        color: _primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      "item dipilih",
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.1,
                        fontWeight: AppFont.w700,
                        color: _textDark,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _showAddItemSheet,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFD9DEE7)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 16, color: _primary),
                      SizedBox(width: 4),
                      Text(
                        "Tambah",
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: AppFont.w700,
                          color: _primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppSearchField(
            controller: _searchController,
            onChanged: _filterItems,
            hintText: "Cari item (baju, celana...)",
            height: 48,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                "DAFTAR ITEM",
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.8,
                  fontWeight: AppFont.w800,
                  color: _textMuted,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _toggleSelectAll,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    isAllSelected ? "Batal semua" : "Pilih semua",
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w800,
                      color: _primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _buildItemCard(ItemLaundry item, bool isSelected) {
    return GestureDetector(
      onTap: () => _toggleItem(item),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEEF0F4)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1B2A41).withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              child: _itemVisual(item.id, isSelected),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _toTitle(item.nama),
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.25,
                  fontWeight: AppFont.w800,
                  color: _textDark,
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isSelected ? _primary : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? _primary : const Color(0xFFD9DEE7),
                  width: 1.5,
                ),
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Colors.white,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyArt(icon: Icons.checkroom_outlined, asset: EmptyArt.laundry),
            const SizedBox(height: 18),
            const Text(
              "Item tidak ditemukan",
              style: TextStyle(
                fontSize: 17,
                fontWeight: AppFont.w800,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Coba kata kunci lain atau tambahkan item baru agar bisa langsung dipakai.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textMuted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  static const _itemAssets = <String, String>{
    'baju': 'assets/icons/ic_baju.webp',
    'celana': 'assets/images/layanan/Celana.webp',
    'handuk': 'assets/images/layanan/Handuk.webp',
    'selimut': 'assets/images/layanan/selimut.webp',
    'jas': 'assets/images/layanan/Jas.webp',
    'kaos kaki': 'assets/images/layanan/Kaos Kaki.webp',
    'kaos': 'assets/images/layanan/kaos.webp',
    'kemeja': 'assets/images/layanan/Kemeja.webp',
    'blouse': 'assets/images/layanan/blouse.webp',
    'jaket': 'assets/images/layanan/jaket.webp',
    'rok': 'assets/images/layanan/rok.webp',
    'dress': 'assets/images/layanan/Dress.webp',
    'gaun': 'assets/images/layanan/gaun.webp',
    'bantal': 'assets/images/layanan/bantal.webp',
    'bed cover': 'assets/images/layanan/bed cover.webp',
    'bedcover': 'assets/images/layanan/bed cover.webp',
    'sprei': 'assets/images/layanan/bed cover.webp',
    'karpet': 'assets/images/layanan/Karpet.webp',
    'tirai': 'assets/images/layanan/tirai.webp',
    'sajadah': 'assets/images/layanan/sajadah.webp',
    'syal': 'assets/images/layanan/syal.webp',
    'hijab': 'assets/images/layanan/hijab.webp',
    'sofa': 'assets/images/layanan/sofa.webp',
    'sepatu': 'assets/images/layanan/snikers.webp',
    'sneakers': 'assets/images/layanan/snikers.webp',
  };

  /// Gambar cadangan yang berbeda-beda, dipakai bila kata kunci sudah dipakai item lain.
  static const _itemPool = <String>[
    'assets/images/layanan/tas.webp',
    'assets/images/layanan/Kaos Kaki.webp',
    'assets/images/layanan/gaun.webp',
    'assets/images/layanan/Dress.webp',
    'assets/images/layanan/sofa.webp',
    'assets/images/layanan/syal.webp',
    'assets/images/layanan/hijab.webp',
    'assets/images/layanan/tirai.webp',
    'assets/images/layanan/Karpet.webp',
    'assets/images/layanan/sajadah.webp',
    'assets/images/layanan/bantal.webp',
    'assets/images/layanan/rok.webp',
    'assets/images/layanan/jaket.webp',
    'assets/images/layanan/blouse.webp',
    'assets/images/layanan/Kemeja.webp',
    'assets/images/layanan/kaos.webp',
  ];

  Map<String, String> _itemPaths = {};

  /// Setiap item diberi gambar yang berbeda. Item yang kata kuncinya belum
  /// dipakai langsung dapat gambarnya, item berikutnya mengambil dari cadangan.
  void _assignItemPaths() {
    final used = <String>{};
    final result = <String, String>{};
    var poolIndex = 0;
    for (final item in _allItems) {
      final key = item.nama.toLowerCase().trim();
      String? path;
      for (final entry in _itemAssets.entries) {
        if (key.contains(entry.key) && !used.contains(entry.value)) {
          path = entry.value;
          break;
        }
      }
      if (path == null) {
        while (poolIndex < _itemPool.length &&
            used.contains(_itemPool[poolIndex])) {
          poolIndex++;
        }
        if (poolIndex < _itemPool.length) {
          path = _itemPool[poolIndex];
        }
      }
      if (path != null) {
        used.add(path);
        result[item.id] = path;
      }
    }
    _itemPaths = result;
  }

  Widget _itemVisual(String itemId, bool isSelected) {
    final path = _itemPaths[itemId];
    final fallback = Icon(
      Icons.local_laundry_service_rounded,
      size: 20,
      color: isSelected ? _primary : _textMuted,
    );
    if (path == null) return fallback;
    return AppAssetImage(
      path,
      width: 26,
      height: 26,
      fit: BoxFit.contain,
      errorWidget: fallback,
    );
  }

  String _toTitle(String value) {
    final words = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    return words
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  void _showAddItemSheet() {
    final TextEditingController nameController = TextEditingController();
    bool isLoading = false;
    String selectedIcon = layananIconAssetNames.first;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              insetPadding: const EdgeInsets.symmetric(horizontal: 32),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    const Text(
                      "Tambah Item Baru",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Input nama
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: "Nama Item",
                        hintText: "Contoh: JAS",
                        labelStyle: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppPalette.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "Pilih ikon",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w700,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 210,
                      child: GridView.builder(
                        padding: EdgeInsets.zero,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                            ),
                        itemCount: layananIconAssetNames.length,
                        itemBuilder: (context, index) {
                          final fileName = layananIconAssetNames[index];
                          final isPicked = fileName == selectedIcon;
                          return GestureDetector(
                            onTap: () =>
                                setDialogState(() => selectedIcon = fileName),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isPicked
                                    ? _primary.withValues(alpha: 0.08)
                                    : const Color(0xFFF5F6F9),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isPicked
                                      ? _primary
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: AppAssetImage(
                                resolveLayananIconPath(fileName),
                                fit: BoxFit.contain,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Submit button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: isLoading
                            ? null
                            : () async {
                                if (nameController.text.trim().isEmpty) return;
                                setDialogState(() => isLoading = true);
                                final itemProvider = dialogContext
                                    .read<ItemProvider>();
                                final navigator = Navigator.of(dialogContext);
                                final res = await itemProvider.saveItem(
                                  nama: nameController.text.trim(),
                                  icon: selectedIcon,
                                );
                                if (!context.mounted) return;

                                if (res['success']) {
                                  if (dialogContext.mounted) {
                                    navigator.pop();
                                  }
                                  CustomToast.show(
                                    context,
                                    message:
                                        res['message'] ??
                                        'Item berhasil ditambahkan',
                                  );
                                  _loadItems();
                                } else {
                                  CustomToast.show(
                                    context,
                                    message:
                                        res['message'] ??
                                        'Gagal menambahkan item',
                                    isError: true,
                                  );
                                }
                                if (dialogContext.mounted) {
                                  setDialogState(() => isLoading = false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppPalette.primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppPalette.primary
                              .withValues(alpha: 0.6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: AppCircularLoader(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                "TAMBAH ITEM",
                                style: TextStyle(
                                  fontWeight: AppFont.w900,
                                  fontSize: 14,
                                  letterSpacing: 1,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
