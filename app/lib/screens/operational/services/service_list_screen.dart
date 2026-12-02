import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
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

class ServiceListScreen extends StatefulWidget {
  const ServiceListScreen({super.key});

  @override
  State<ServiceListScreen> createState() => _ServiceListScreenState();
}

class _ServiceListScreenState extends State<ServiceListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedUnitFilter = 'Semua';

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
    final productCount = categories.fold<int>(
      0,
      (total, c) => total + c.products.length,
    );

    return ManagementScaffold(
      title: 'Kelola Layanan',
      subtitle: 'Atur kategori, harga, dan durasi layanan outlet.',
      stats: [
        ManagementStat(
          icon: Icons.category_outlined,
          value: '${categories.length}',
          label: 'Kategori',
        ),
        ManagementStat(
          icon: Icons.local_laundry_service_outlined,
          value: '$productCount',
          label: 'Layanan',
        ),
      ],
      actionLabel: canCreate ? 'Tambah Layanan' : null,
      onAction: canCreate
          ? () {
              serviceProvider.clearState();
              Navigator.pushNamed(
                context,
                '/add-service',
              ).then((_) => _refreshData());
            }
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: AppSearchField(
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              hintText: 'Cari Layanan',
            ),
          ),
          _buildFilterBar(categories),
          Expanded(
            child: serviceProvider.isLoading
                ? const ManagementListSkeleton(grouped: true)
                : categories.isEmpty
                ? const EmptyStateWidget(
                    message: "Belum ada layanan terdaftar.",
                  )
                : _buildServiceList(
                    serviceProvider,
                    canUpdate: canUpdate,
                    canDelete: canDelete,
                  ),
          ),
        ],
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
    final sortedUnits = units.toList()
      ..sort((a, b) => a == 'Semua' ? -1 : a.compareTo(b));

    return SizedBox(
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        itemCount: sortedUnits.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final unit = sortedUnits[index];
          final isSelected = _selectedUnitFilter == unit;

          return GestureDetector(
            onTap: () => setState(() => _selectedUnitFilter = unit),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? AppPalette.primary : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? AppPalette.primary : managementBorder,
                ),
              ),
              child: Text(
                unit == 'Semua'
                    ? 'Semua'
                    : TransactionProvider.displayUnit(unit).toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: isSelected ? Colors.white : AppPalette.ink,
                ),
              ),
            ),
          );
        },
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
    final displayProducts = _selectedUnitFilter == 'Semua'
        ? category.products
              .where(
                (p) =>
                    p.name.toLowerCase().contains(_searchQuery.toLowerCase()),
              )
              .toList()
        : category.products
              .where(
                (p) =>
                    p.unit == _selectedUnitFilter &&
                    p.name.toLowerCase().contains(_searchQuery.toLowerCase()),
              )
              .toList();

    if (displayProducts.isEmpty) return const SizedBox.shrink();

    return ManagementCard(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppPalette.ink,
                    fontWeight: AppFont.w800,
                  ),
                ),
                if (category.processes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    category.processes.join('  •  '),
                    style: const TextStyle(
                      color: AppPalette.muted,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: managementBorder),
          for (final product in displayProducts)
            _buildProductItem(
              product,
              category,
              serviceProvider,
              canDelete: canDelete,
            ),
          if (canUpdate)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _buildCardButton(
                      label: 'Ubah',
                      icon: Icons.edit_outlined,
                      foreground: AppPalette.ink,
                      background: const Color(0xFFF4F6F9),
                      onTap: () {
                        serviceProvider.loadCategoryForEdit(category);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                AddServiceScreen(existingCategory: category),
                          ),
                        ).then((_) => _refreshData());
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildCardButton(
                      label: 'Tambah Produk',
                      icon: Icons.add_rounded,
                      foreground: AppPalette.primary,
                      background: AppPalette.primarySoft,
                      onTap: () => _quickAddProduct(category),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProductItem(
    ServiceProduct product,
    ServiceCategory category,
    ServiceProvider provider, {
    required bool canDelete,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 4),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Image.asset(
              product.iconPath,
              errorBuilder: (_, _, _) => const Icon(
                Icons.local_laundry_service_outlined,
                color: AppPalette.primary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${CurrencyFormatter.formatToRupiah(product.price)} / ${TransactionProvider.displayUnit(product.unit)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w800,
                    color: AppPalette.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.duration} ${product.durationUnit}'
                  '${product.minimalOrder != null ? '  •  Min. order ${product.minimalOrder! % 1 == 0 ? product.minimalOrder!.toStringAsFixed(0) : product.minimalOrder!.toStringAsFixed(1)} ${TransactionProvider.displayUnit(product.unit)}' : ''}',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: 'Hapus produk',
              onPressed: () =>
                  _confirmDeleteProduct(product, category, provider),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppPalette.muted,
                size: 20,
              ),
            ),
        ],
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
      height: 42,
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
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
            borderRadius: BorderRadius.circular(12),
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
            child: const Text("Ya, Hapus", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
