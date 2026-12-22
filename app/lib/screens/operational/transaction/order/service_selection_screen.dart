import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/responsive_center.dart';
import 'package:piposmart_pro/shared/widgets/layanan_icon_image.dart';
import 'package:provider/provider.dart';
import '../../../../data/models/service_model.dart';
import '../../../../providers/service_provider.dart';
import '../../../../providers/transaction_provider.dart';
import '../../../../shared/widgets/custom_toast.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../widgets/modal_input_qty.dart';

/// Pemilihan layanan: pilih berulang tanpa keluar layar.
/// Pilihan dan total tampil di bar bawah; tekan Selesai untuk kembali.
class ServiceSelectionScreen extends StatefulWidget {
  const ServiceSelectionScreen({super.key});

  @override
  State<ServiceSelectionScreen> createState() => _ServiceSelectionScreenState();
}

class _ServiceSelectionScreenState extends State<ServiceSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedUnitFilter = 'SEMUA';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ServiceProvider>().fetchServices();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final serviceProvider = context.watch<ServiceProvider>();
    final trx = context.watch<TransactionProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text(
          'Pilih Layanan',
          style: TextStyle(
            color: Colors.black,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/service-list'),
            child: const Text(
              'Kelola',
              style: TextStyle(
                color: AppPalette.primary,
                fontWeight: AppFont.w700,
              ),
            ),
          ),
        ],
      ),
      body: ResponsiveCenter(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSearchField(
                    controller: _searchController,
                    hintText: 'Cari layanan',
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                  const SizedBox(height: 12),
                  _buildUnitFilterBar(serviceProvider.categories),
                ],
              ),
            ),
            Expanded(
              child: serviceProvider.isLoading
                  ? const ManagementListSkeleton(grouped: true)
                  : serviceProvider.categories.isEmpty
                  ? const EmptyStateWidget(
                      icon: Icons.design_services_outlined,
                      message: 'Belum ada layanan yang tersedia',
                    )
                  : _buildServiceList(serviceProvider, trx),
            ),
            _buildSelectionBar(trx),
          ],
        ),
      ),
    );
  }

  Widget _buildUnitFilterBar(List<ServiceCategory> categories) {
    final units = {'SEMUA'};
    for (final cat in categories) {
      for (final prod in cat.products) {
        if (prod.unit.isNotEmpty) units.add(prod.unit.toUpperCase());
      }
    }
    final sortedUnits = units.toList()
      ..sort((a, b) => a == 'SEMUA' ? -1 : a.compareTo(b));

    return Row(
      children: [
        for (var i = 0; i < sortedUnits.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _unitPill(sortedUnits[i])),
        ],
      ],
    );
  }

  Widget _unitPill(String unit) {
    final active = _selectedUnitFilter == unit;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedUnitFilter = unit),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppPalette.primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? AppPalette.primary : const Color(0xFFD9DEE7),
          ),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: AppFont.w800,
            color: active ? Colors.white : AppPalette.muted,
          ),
          child: Text(TransactionProvider.displayUnit(unit).toUpperCase()),
        ),
      ),
    );
  }

  bool _matchesUnit(ServiceProduct p) =>
      _selectedUnitFilter == 'SEMUA' ||
      p.unit.toUpperCase() == _selectedUnitFilter;

  bool _matchesSearch(String text) =>
      text.toLowerCase().contains(_searchQuery.toLowerCase());

  Widget _buildServiceList(
    ServiceProvider serviceProvider,
    TransactionProvider trx,
  ) {
    final items = <(ServiceCategory, ServiceProduct)>[];
    for (final category in serviceProvider.categories) {
      for (final p in category.products) {
        if (_matchesUnit(p) && _matchesSearch(p.name)) {
          items.add((category, p));
        }
      }
    }

    if (items.isEmpty) {
      return const EmptyStateWidget(
        imagePath: MascotAssets.emptySearch,
        message: 'Tidak ada layanan yang sesuai',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final (category, product) = items[index];
        return _buildServiceCard(category.name, product, trx);
      },
    );
  }

  Widget _buildServiceCard(
    String categoryName,
    ServiceProduct product,
    TransactionProvider trx,
  ) {
    final inCart = trx.cartItems
        .where((i) => i.productId == product.id)
        .fold<double>(0, (sum, i) => sum + i.qty);
    final unit = TransactionProvider.displayUnit(product.unit);
    final minOrder = product.minimalOrder;
    final selected = inCart > 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showQtyModal(categoryName, product),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppPalette.primary : const Color(0xFFD9DEE7),
              width: selected ? 1.5 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F2A44).withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F3F6),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.primary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Flexible(
                              child: Align(
                                alignment: Alignment.topRight,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.schedule_rounded,
                                        size: 13,
                                        color: AppPalette.muted,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '${product.duration} ${product.durationUnit}'
                                          '${minOrder != null ? '  ·  Min ${_fmtQty(minOrder)} $unit' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppPalette.muted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                            color: AppPalette.ink,
                          ),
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
                  const SizedBox(width: 8),
                  if (!selected)
                    _buildCardAction(categoryName, product, trx, inCart, unit),
                ],
              ),
              if (selected) ...[
                const SizedBox(height: 14),
                _buildQtyBar(categoryName, product, trx, inCart, unit),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Bar jumlah di bawah kartu saat layanan sudah dipilih, dengan label
  /// "Ubah jumlah" supaya jelas bahwa jumlahnya bisa diedit.
  Widget _buildQtyBar(
    String categoryName,
    ServiceProduct product,
    TransactionProvider trx,
    double inCart,
    String unit,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Ubah jumlah',
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w700,
                color: AppPalette.muted,
              ),
            ),
          ),
          _buildCardAction(categoryName, product, trx, inCart, unit),
        ],
      ),
    );
  }

  /// Aksi di kanan kartu: tombol "Tambah" jika belum dipilih,
  /// atau stepper − qty + jika sudah ada di keranjang.
  Widget _buildCardAction(
    String categoryName,
    ServiceProduct product,
    TransactionProvider trx,
    double inCart,
    String unit,
  ) {
    if (inCart <= 0) {
      return const Padding(
        padding: EdgeInsets.all(4),
        child: Icon(
          Icons.add_circle_rounded,
          size: 32,
          color: AppPalette.primary,
        ),
      );
    }

    final index = trx.cartItems.indexWhere((i) => i.productId == product.id);

    void change(double delta) {
      if (index < 0) return;
      try {
        trx.updateCartItemQuantity(index, trx.cartItems[index].qty + delta);
      } on ArgumentError catch (error) {
        CustomToast.show(
          context,
          message: error.message.toString(),
          isError: true,
        );
      }
    }

    final double? minOrder = product.minimalOrder;
    final bool atMin = minOrder != null && inCart <= minOrder;

    Widget roundBtn(IconData icon, VoidCallback? onTap, {required bool solid}) {
      return InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: solid ? AppPalette.primary : Colors.white,
            shape: BoxShape.circle,
            border: solid ? null : Border.all(color: const Color(0xFFD9DEE7)),
          ),
          child: Icon(
            icon,
            size: 18,
            color: solid
                ? Colors.white
                : (onTap == null
                      ? const Color(0xFFB8BFCC)
                      : const Color(0xFF6B7280)),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        roundBtn(
          Icons.remove_rounded,
          atMin ? null : () => change(-1),
          solid: false,
        ),
        const SizedBox(width: 8),
        Container(
          constraints: const BoxConstraints(minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFD9DEE7)),
          ),
          child: Text(
            '${_fmtQty(inCart)} $unit',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        roundBtn(Icons.add_rounded, () => change(1), solid: true),
      ],
    );
  }

  Widget _buildSelectionBar(TransactionProvider trx) {
    final count = trx.cartItems.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    count == 0 ? 'Belum ada layanan' : '$count layanan dipilih',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    CurrencyFormatter.formatToRupiah(trx.subtotalRaw),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: AppFont.w900,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: count == 0 ? null : () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  disabledBackgroundColor: const Color(0xFFE5E8EE),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'SELESAI',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: AppFont.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtQty(num value) {
    // Pakai formatter yang sama dengan layar order agar desimal (sampai 4 digit)
    // tidak dibulatkan menjadi 1 digit.
    return TransactionProvider.formatServiceQty(value.toDouble());
  }

  void _showQtyModal(String categoryName, ServiceProduct product) {
    final provider = context.read<TransactionProvider>();
    final hasExistingService = provider.cartItems.any(
      (item) =>
          item.categoryName == categoryName &&
          item.serviceName == product.name &&
          item.productId == product.id,
    );

    // Qty yang sudah ada di keranjang ditampilkan apa adanya (mis. 11.0 kg),
    // bukan dimulai dari 1 lagi.
    final existingQty = provider.cartItems
        .where((i) => i.productId == product.id)
        .fold<double>(0, (sum, i) => sum + i.qty);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ModalInputQty(
        serviceName: product.name,
        price: product.price.toDouble(),
        unit: product.unit,
        minimalOrder: product.minimalOrder,
        hasExistingService: hasExistingService,
        initialQty: existingQty > 0 ? existingQty : null,
        onConfirm: (qty, selectedItems, mergeDuplicate) {
          try {
            if (existingQty > 0) {
              // Mode ubah jumlah: ganti baris lama dengan jumlah baru.
              for (var i = provider.cartItems.length - 1; i >= 0; i--) {
                if (provider.cartItems[i].productId == product.id) {
                  provider.removeCartItem(i);
                }
              }
            }
            final groupKey = provider.addServiceToCart(
              categoryName: categoryName,
              serviceName: product.name,
              price: product.price.toDouble(),
              qty: qty,
              duration: product.duration,
              durationUnit: product.durationUnit,
              unit: product.unit,
              iconPath: product.iconPath,
              minimalOrder: product.minimalOrder,
              productId: product.id,
              mergeDuplicate: mergeDuplicate,
            );
            provider.setOptionalItemsForService(
              groupKey,
              selectedItems
                  .map(
                    (item) => {
                      'id': item.id,
                      'name': item.nama,
                      'qty': item.qty,
                    },
                  )
                  .toList(),
            );
            // Hanya tutup modal; layar pilihan tetap terbuka.
            Navigator.pop(sheetContext);
          } on ArgumentError catch (error) {
            CustomToast.show(
              context,
              message: error.message.toString(),
              isError: true,
            );
          }
        },
      ),
    );
  }
}
