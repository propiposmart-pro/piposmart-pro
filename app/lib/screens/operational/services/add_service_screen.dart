// lib/screens/operational/services/add_service_screen.dart

import 'package:piposmart_pro/data/models/service_model.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/screens/operational/services/add_product_screen.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import '../../../providers/service_provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/layanan_icon_image.dart';

class AddServiceScreen extends StatefulWidget {
  final ServiceCategory? existingCategory;
  const AddServiceScreen({super.key, this.existingCategory});

  @override
  State<AddServiceScreen> createState() => _AddServiceScreenState();
}

class _AddServiceScreenState extends State<AddServiceScreen> {
  final _nameController = TextEditingController();
  List<String> _selectedProcesses = [];

  // Canonical order for the laundry steps, so the saved/displayed process
  // always reads "Cuci → Kering → Lipat → Setrika → Packing → Titip" regardless
  // of the order
  // the user tapped the checkboxes. Unknown/legacy steps sort to the end.
  static const List<String> _processOrder = [
    'Cuci',
    'Kering',
    'Lipat',
    'Setrika',
    'Packing',
    'Titip',
  ];

  int _processRank(String process) {
    final index = _processOrder.indexOf(process);
    return index == -1 ? _processOrder.length : index;
  }

  void _sortProcesses() {
    _selectedProcesses.sort(
      (a, b) => _processRank(a).compareTo(_processRank(b)),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ServiceProvider>();
      provider.clearState();
      if (widget.existingCategory != null) {
        final cat = widget.existingCategory!;
        _nameController.text = cat.name;
        setState(() {
          _selectedProcesses = List.from(cat.processes);
          _sortProcesses();
        });
        provider.updateCategoryInfo(cat.name, cat.processes);
        for (var product in cat.products) {
          provider.addProduct(product);
        }
      }
    });
  }

  void _toggleProcess(String process) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_selectedProcesses.contains(process)) {
        _selectedProcesses.remove(process);
      } else {
        _selectedProcesses.add(process);
      }
      _sortProcesses();
    });
  }

  // --- LOGIKA VALIDASI SEBELUM SIMPAN ---
  bool _validateInput(ServiceProvider provider) {
    if (_nameController.text.trim().isEmpty) {
      CustomToast.show(
        context,
        message: "Nama kategori wajib diisi",
        isError: true,
      );
      return false;
    }
    if (_selectedProcesses.isEmpty) {
      CustomToast.show(
        context,
        message: "Pilih minimal satu proses",
        isError: true,
      );
      return false;
    }
    if (provider.tempProducts.isEmpty) {
      CustomToast.show(
        context,
        message: "Tambahkan minimal satu jenis produk",
        isError: true,
      );
      return false;
    }
    return true;
  }

  Future<void> _submit(ServiceProvider serviceProvider) async {
    // Eksekusi validasi lokal
    if (!_validateInput(serviceProvider)) return;

    HapticFeedback.mediumImpact();
    serviceProvider.updateCategoryInfo(
      _nameController.text,
      _selectedProcesses,
    );

    final res = widget.existingCategory != null
        ? await serviceProvider.updateFullService(widget.existingCategory!.id)
        : await serviceProvider.saveFullService();

    if (res['success'] && mounted) {
      CustomToast.show(context, message: res['message']);
      Navigator.pop(context);
    } else if (mounted) {
      CustomToast.show(context, message: res['message'], isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final serviceProvider = context.watch<ServiceProvider>();
    final products = serviceProvider.tempProducts;

    return ManagementScaffold(
      title: widget.existingCategory != null
          ? 'Edit Layanan'
          : 'Tambah Layanan',
      subtitle: 'Isi kategori, proses pengerjaan, dan produknya.',
      actionLabel: widget.existingCategory != null
          ? 'Simpan Perubahan'
          : 'Simpan Layanan',
      actionIcon: Icons.check_rounded,
      actionLoading: serviceProvider.isLoading,
      onAction: () => _submit(serviceProvider),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        children: [
          ManagementCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ManagementTextField(
                  controller: _nameController,
                  label: 'Nama kategori',
                  hint: 'Kiloan, Satuan, Karpet, dll',
                ),
                const SizedBox(height: 16),
                const ManagementFieldLabel('Diproses'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _processOrder.map(_buildProcessChip).toList(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 0, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Jenis Produk',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddProductModal(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah Produk'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppPalette.primary,
                    backgroundColor: AppPalette.primarySoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (products.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  AppAssetImage(
                    MascotAssets.emptyProduk,
                    width: 160,
                    height: 160,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Belum ada produk',
                    style: TextStyle(
                      color: AppPalette.muted,
                      fontSize: 13,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final item in products)
              _buildProductItem(item, serviceProvider),
        ],
      ),
    );
  }

  Widget _buildProductItem(ServiceProduct item, ServiceProvider provider) {
    return ManagementCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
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
            child: LayananIconImage(path: item.iconPath, size: 32),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${CurrencyFormatter.formatToRupiah(item.price)} / ${TransactionProvider.displayUnit(item.unit)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w800,
                    color: AppPalette.primary,
                  ),
                ),
                if (item.minimalOrder != null && item.minimalOrder! > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Min. order ${item.minimalOrder!.toStringAsFixed(item.minimalOrder! % 1 == 0 ? 0 : 1)} ${TransactionProvider.displayUnit(item.unit)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ManagementActionMenu(
            onEdit: () => _showAddProductModal(context, existingProduct: item),
            onDelete: () => provider.removeProduct(item.id),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessChip(String label) {
    final bool isSelected = _selectedProcesses.contains(label);
    return GestureDetector(
      onTap: () => _toggleProcess(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppPalette.primarySoft : managementField,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppPalette.primary : managementBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: AppFont.w700,
            color: isSelected ? AppPalette.primary : AppPalette.ink,
          ),
        ),
      ),
    );
  }

  void _showAddProductModal(
    BuildContext context, {
    ServiceProduct? existingProduct,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AddProductScreen(existingProduct: existingProduct),
      ),
    );
  }
}
