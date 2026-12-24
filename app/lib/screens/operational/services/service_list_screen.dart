import 'package:piposmart_pro/core/theme/app_font.dart';
// lib/screens/operational/services/service_list_screen.dart

import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/screens/operational/services/add_service_screen.dart';
import 'package:piposmart_pro/screens/operational/services/add_product_screen.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/service_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../data/models/service_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/shared/widgets/layanan_icon_image.dart';

class ServiceListScreen extends StatefulWidget {
  const ServiceListScreen({super.key});

  @override
  State<ServiceListScreen> createState() => _ServiceListScreenState();
}

class _ServiceListScreenState extends State<ServiceListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedUnitFilter = 'Semua';
  final Set<String> _collapsedCategories = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshData();
    });
  }

  Future<void> _refreshData() async {
    if (mounted) {
      await context.read<ServiceProvider>().fetchServices();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _quickAddProduct(ServiceCategory category) async {
    final provider = context.read<ServiceProvider>();
    provider.loadCategoryForEdit(category);
    final initialCount = category.products.length;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddProductScreen()),
    );

    if (!mounted) return;

    if (provider.tempProducts.length > initialCount) {
      final res = await provider.updateFullService(category.id);
      if (mounted) {
        CustomToast.show(
          context,
          message: res['message'],
          isError: !res['success'],
        );
        if (res['success']) _refreshData();
      }
    } else {
      provider.clearState();
    }
  }

  @override
  Widget build(BuildContext context) {
    final serviceProvider = context.watch<ServiceProvider>();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAccess('layanan', 'create');
    final canUpdate = auth.canAccess('layanan', 'update');
    final canDelete = auth.canAccess('layanan', 'delete');
    final categories = serviceProvider.categories;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F9),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            _buildHeader(canCreate, serviceProvider),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: AppSearchField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                hintText: 'Cari layanan',
              ),
            ),
            _buildFilterBar(categories),
            Expanded(
              child: serviceProvider.isLoading
                  ? const ManagementListSkeleton(grouped: true)
                  : categories.isEmpty
                  ? const EmptyStateWidget(
                      imagePath: MascotAssets.emptyKategori,
                      imageWidth: 200,
                      message: 'Belum ada layanan terdaftar.',
                    )
                  : RefreshIndicator(
                      color: AppPalette.primary,
                      onRefresh: _refreshData,
                      child: _buildServiceList(
                        serviceProvider,
                        canUpdate: canUpdate,
                        canDelete: canDelete,
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: canCreate
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      serviceProvider.clearState();
                      Navigator.pushNamed(
                        context,
                        '/add-service',
                      ).then((_) => _refreshData());
                    },
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Tambah Layanan',
                      style: TextStyle(fontSize: 15, fontWeight: AppFont.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildHeader(bool canCreate, ServiceProvider provider) {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Text(
              'Kelola Layanan',
              style: TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: AppFont.w800,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(
                  Icons.chevron_left,
                  color: Colors.black,
                  size: 30,
                ),
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar(List<ServiceCategory> categories) {
    final units = {'Semua'};
    for (var cat in categories) {
      for (var prod in cat.products) {
        if (prod.unit.isNotEmpty) units.add(prod.unit);
      }
    }
    // Urutan tetap: Semua, KG, PCS, M². Satuan lain menyusul sesuai abjad.
    const unitOrder = ['SEMUA', 'KG', 'PCS', 'M²'];
    int rank(String u) {
      final i = unitOrder.indexOf(u.toUpperCase());
      return i >= 0 ? i : unitOrder.length;
    }

    final sortedUnits = units.toList()
      ..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.compareTo(b);
      });

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      child: Row(
        children: [
          for (var i = 0; i < sortedUnits.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _unitPill(sortedUnits[i])),
          ],
        ],
      ),
    );
  }

  Widget _unitPill(String unit) {
    final isSelected = _selectedUnitFilter == unit;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedUnitFilter = unit),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppPalette.primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? AppPalette.primary : const Color(0xFFD9DEE7),
          ),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: AppFont.w800,
            color: isSelected ? Colors.white : AppPalette.muted,
          ),
          child: Text(
            unit == 'Semua'
                ? 'Semua'
                : TransactionProvider.displayUnit(unit).toUpperCase(),
          ),
        ),
      ),
    );
  }

  Widget _buildServiceList(
    ServiceProvider serviceProvider, {
    required bool canUpdate,
    required bool canDelete,
  }) {
    final filteredCategories = serviceProvider.categories.where((cat) {
      final matchesSearch =
          cat.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          cat.products.any(
            (p) => p.name.toLowerCase().contains(_searchQuery.toLowerCase()),
          );

      if (_selectedUnitFilter == 'Semua') return matchesSearch;

      final hasMatchingUnit = cat.products.any(
        (p) => p.unit == _selectedUnitFilter,
      );
      return matchesSearch && hasMatchingUnit;
    }).toList();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      itemCount: filteredCategories.length,
      itemBuilder: (context, index) {
        return _buildCategoryCard(
          filteredCategories[index],
          serviceProvider,
          canUpdate: canUpdate,
          canDelete: canDelete,
        );
      },
    );
  }

  Widget _buildCategoryCard(
    ServiceCategory category,
    ServiceProvider serviceProvider, {
    required bool canUpdate,
    required bool canDelete,
  }) {
    final query = _searchQuery.toLowerCase();
    final displayProducts = category.products
        .where(
          (p) =>
              (_selectedUnitFilter == 'Semua' ||
                  p.unit == _selectedUnitFilter) &&
              p.name.toLowerCase().contains(query),
        )
        .toList();

    if (displayProducts.isEmpty) return const SizedBox.shrink();

    final prices = displayProducts.map((p) => p.price).toList()..sort();
    final priceText = prices.first == prices.last
        ? CurrencyFormatter.formatToRupiah(prices.first)
        : '${CurrencyFormatter.formatToRupiah(prices.first)} – ${CurrencyFormatter.formatToRupiah(prices.last)}';
    final open = !_collapsedCategories.contains(category.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() {
              open
                  ? _collapsedCategories.add(category.id)
                  : _collapsedCategories.remove(category.id);
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppPalette.info.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppPalette.info.withValues(alpha: 0.35),
                      ),
                    ),
                    child: LayananIconImage(
                      path: displayProducts.first.iconPath,
                      size: 30,
                      placeholderColor: AppPalette.info,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: AppFont.w800,
                            color: AppPalette.info,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${displayProducts.length} produk  ·  $priceText',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 24,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final product in displayProducts) ...[
                          _productChip(
                            product,
                            category,
                            serviceProvider,
                            canDelete: canDelete,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (canUpdate) ...[
                          const SizedBox(height: 14),
                          const Divider(height: 1, color: Color(0xFFEEF0F4)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _footerButton(
                                  label: 'Ubah Layanan',
                                  icon: Icons.edit_rounded,
                                  foreground: AppPalette.ink,
                                  background: Colors.white,
                                  border: const Color(0xFFD9DEE7),
                                  onTap: () {
                                    serviceProvider.loadCategoryForEdit(
                                      category,
                                    );
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => AddServiceScreen(
                                          existingCategory: category,
                                        ),
                                      ),
                                    ).then((_) => _refreshData());
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _footerButton(
                                  label: 'Tambah Produk',
                                  icon: Icons.add_rounded,
                                  foreground: AppPalette.primary,
                                  background: AppPalette.primarySoft,
                                  border: null,
                                  onTap: () => _quickAddProduct(category),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _productChip(
    ServiceProduct product,
    ServiceCategory category,
    ServiceProvider provider, {
    required bool canDelete,
  }) {
    final unit = TransactionProvider.displayUnit(product.unit);
    final hasDuration = product.duration > 0 && product.durationUnit.isNotEmpty;
    return Container(
      padding: EdgeInsets.fromLTRB(14, 14, canDelete ? 8 : 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD9DEE7), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F2A44).withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 60,
            height: 60,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F6F8),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEEF0F4)),
            ),
            child: LayananIconImage(
              path: product.iconPath,
              size: 40,
              placeholderColor: AppPalette.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    if (hasDuration) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.schedule_rounded,
                        size: 13,
                        color: AppPalette.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${product.duration} ${product.durationUnit}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${CurrencyFormatter.formatToRupiah(product.price)} / $unit',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
          ),
          if (canDelete)
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _confirmDeleteProduct(product, category, provider),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppPalette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _footerButton({
    required String label,
    required IconData icon,
    required Color foreground,
    required Color background,
    required Color? border,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
          border: border == null ? null : Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: AppFont.w700,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleAction({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD9DEE7)),
        ),
        child: Icon(icon, size: 18, color: AppPalette.ink),
      ),
    );
  }

  Widget _buildCardButton({
    required String label,
    required IconData icon,
    required Color foreground,
    required Color background,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 44,
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 17),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, fontWeight: AppFont.w700),
        ),
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          backgroundColor: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  void _confirmDeleteProduct(
    ServiceProduct product,
    ServiceCategory category,
    ServiceProvider provider,
  ) {
    HapticFeedback.heavyImpact();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Hapus Produk?", style: TextStyle()),
        content: Text(
          "Yakin ingin menghapus '${product.name}' dari kategori ${category.name}?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              final mainContext = this.context;
              Navigator.pop(context);

              provider.loadCategoryForEdit(category);
              provider.removeProduct(product.id);
              final res = await provider.updateFullService(category.id);

              if (!mainContext.mounted) return;
              CustomToast.show(
                mainContext,
                message: res['message'],
                isError: !res['success'],
              );
              if (res['success']) _refreshData();
            },
            child: Text(
              "Ya, Hapus",
              style: TextStyle(color: AppPalette.primary),
            ),
          ),
        ],
      ),
    );
  }
}
