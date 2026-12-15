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
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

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

    return ManagementScaffold(
      title: 'Kelola Layanan',
      light: true,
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
                    imagePath: MascotAssets.emptyKategori,
                    imageWidth: 200,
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
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
        itemCount: sortedUnits.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final unit = sortedUnits[index];
          final isSelected = _selectedUnitFilter == unit;

          return GestureDetector(
            onTap: () => setState(() => _selectedUnitFilter = unit),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? AppPalette.primary : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected ? AppPalette.primary : managementBorder,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppPalette.primary.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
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

    final prices = displayProducts.map((p) => p.price).toList()..sort();
    final priceText = prices.first == prices.last
        ? CurrencyFormatter.formatToRupiah(prices.first)
        : '${CurrencyFormatter.formatToRupiah(prices.first)} – ${CurrencyFormatter.formatToRupiah(prices.last)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('svc-${category.id}'),
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          shape: const RoundedRectangleBorder(side: BorderSide.none),
          collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
          iconColor: AppPalette.ink,
          collapsedIconColor: AppPalette.muted,
          leading: Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Image.asset(
              displayProducts.first.iconPath,
              errorBuilder: (_, _, _) => const Icon(
                Icons.local_laundry_service_outlined,
                color: AppPalette.primary,
              ),
            ),
          ),
          title: Text(
            category.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              color: AppPalette.ink,
              fontWeight: AppFont.w800,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${displayProducts.length} produk  •  $priceText',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w600,
                color: AppPalette.muted,
              ),
            ),
          ),
          children: [
            if (category.processes.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final process in category.processes)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.primarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            process,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: AppFont.w700,
                              color: AppPalette.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            for (var i = 0; i < displayProducts.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: managementBorder),
              _buildProductItem(
                displayProducts[i],
                category,
                serviceProvider,
                canDelete: canDelete,
              ),
            ],
            if (canUpdate) ...[
              const SizedBox(height: 12),
              Row(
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
                    flex: 2,
                    child: _buildCardButton(
                      label: 'Tambah Produk',
                      icon: Icons.add_rounded,
                      foreground: Colors.white,
                      background: AppPalette.primary,
                      onTap: () => _quickAddProduct(category),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProductItem(
    ServiceProduct product,
    ServiceCategory category,
    ServiceProvider provider, {
    required bool canDelete,
  }) {
    final minText = product.minimalOrder != null
        ? 'Min. ${product.minimalOrder! % 1 == 0 ? product.minimalOrder!.toStringAsFixed(0) : product.minimalOrder!.toStringAsFixed(1)} ${TransactionProvider.displayUnit(product.unit)}'
        : null;
    final unit = TransactionProvider.displayUnit(product.unit);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(
              product.iconPath,
              errorBuilder: (_, _, _) => const Icon(
                Icons.local_laundry_service_outlined,
                color: AppPalette.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: CurrencyFormatter.formatToRupiah(product.price),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                          color: AppPalette.primary,
                        ),
                      ),
                      TextSpan(
                        text: ' / $unit',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w600,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.duration} ${product.durationUnit}${minText != null ? '  •  $minText' : ''}',
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: 'Hapus produk',
              visualDensity: VisualDensity.compact,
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
      height: 46,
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
          side: background == Colors.white
              ? const BorderSide(color: managementBorder)
              : null,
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
            child: const Text("Ya, Hapus", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
