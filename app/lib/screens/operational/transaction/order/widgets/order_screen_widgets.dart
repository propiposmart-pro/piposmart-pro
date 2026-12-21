part of '../order_screen.dart';

extension _OrderScreenWidgets on _OrderScreenState {
  Widget _buildCustomerSection(Customer? customer) {
    final canChange = !_isEditMode;
    final hasDeposit = customer?.hasDeposit == true;
    final isBirthday = customer?.isBirthdayToday == true;

    void openPicker() {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CustomerSelectionScreen()),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: canChange ? openPicker : null,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9ECF1)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F2A44).withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              if (customer != null)
                ClipOval(
                  child: Image.asset(
                    customerAvatarAsset(customer.gender),
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                )
              else
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: AppPalette.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_add_alt_1_rounded,
                    color: AppPalette.primary,
                    size: 22,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer?.name ?? 'Belum ada pelanggan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: AppFont.w800,
                        fontSize: 15,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      customer == null
                          ? 'Pilih pelanggan untuk mulai'
                          : [
                              if (customer.kode.isNotEmpty) '#${customer.kode}',
                              if (isBirthday) 'Ulang tahun hari ini 🎂',
                            ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppPalette.muted,
                      ),
                    ),
                    if (hasDeposit) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 12,
                              color: AppPalette.primary,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                customer!.depositSummary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (canChange)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        customer == null
                            ? Icons.search_rounded
                            : Icons.swap_horiz_rounded,
                        size: 16,
                        color: AppPalette.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        customer == null ? 'Cari' : 'Ganti',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w700,
                          color: AppPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tombol "Ulangi order terakhir": salin item order terakhir pelanggan ke
  /// keranjang dalam 1 tap.
  Widget _buildRepeatOrderButton(
    Customer customer,
    TransactionProvider trxProvider,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _isRepeating
              ? null
              : () => _handleRepeatOrder(customer, trxProvider),
          icon: _isRepeating
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppPalette.primary,
                    ),
                  ),
                )
              : const Icon(
                  Icons.replay_rounded,
                  size: 18,
                  color: AppPalette.primary,
                ),
          label: Text(
            _isRepeating ? 'Memuat order terakhir...' : 'Ulangi Order Terakhir',
            style: const TextStyle(
              color: AppPalette.primary,
              fontWeight: AppFont.w700,
              fontSize: 13,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: AppPalette.primary.withValues(alpha: 0.4)),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleRepeatOrder(
    Customer customer,
    TransactionProvider trxProvider,
  ) async {
    final trxId = customer.lastTransactionId;
    if (trxId == null || trxId.isEmpty) return;
    HapticFeedback.mediumImpact();
    setState(() => _isRepeating = true);
    final ok = await trxProvider.repeatLastOrder(trxId);
    if (!mounted) return;
    setState(() => _isRepeating = false);
    CustomToast.show(
      context,
      message: ok
          ? 'Order terakhir dimuat. Silakan cek & lanjut bayar.'
          : 'Gagal memuat order terakhir',
      isError: !ok,
    );
  }

  /// Chip "Tambah Cepat": layanan tersering (ranking global se-outlet dari
  /// backend, fallback ke pemakaian lokal & prioritas) — tambah 1 tap tanpa
  /// masuk ke layar Pilih Layanan.
  Widget _buildQuickAddSection(TransactionProvider trxProvider) {
    final serviceProvider = context.watch<ServiceProvider>();

    final pairs = <MapEntry<ServiceCategory, ServiceProduct>>[];
    for (final cat in serviceProvider.categories) {
      for (final product in cat.products) {
        pairs.add(MapEntry(cat, product));
      }
    }
    if (pairs.isEmpty) return const SizedBox.shrink();

    final popularity = serviceProvider.popularity;
    pairs.sort((a, b) {
      // 1. Tersering se-outlet (data transaksi nyata dari backend).
      final pa = popularity[a.value.id] ?? 0;
      final pb = popularity[b.value.id] ?? 0;
      if (pa != pb) return pb.compareTo(pa);
      // 2. Fallback: frekuensi pemakaian lokal perangkat ini.
      final ua = _usageCounts[a.value.id] ?? 0;
      final ub = _usageCounts[b.value.id] ?? 0;
      if (ua != ub) return ub.compareTo(ua);
      // 3. Fallback terakhir: prioritas layanan.
      return b.value.priority.compareTo(a.value.priority);
    });

    // Maksimal 3 chip, masing-masing dari kategori berbeda. Prioritas: layanan
    // yang terakhir dipakai (paling baru dulu). Jika belum cukup, dilengkapi
    // dari ranking popularitas, tetap dengan kategori yang belum dipakai.
    final byId = {for (final p in pairs) p.value.id: p};
    final top = <MapEntry<ServiceCategory, ServiceProduct>>[];
    final usedCategories = <String>{};
    void pick(MapEntry<ServiceCategory, ServiceProduct> entry) {
      if (top.length >= 3) return;
      if (usedCategories.add(entry.key.id)) top.add(entry);
    }

    for (final id in _recentServiceIds) {
      final entry = byId[id];
      if (entry != null) pick(entry);
    }
    for (final entry in pairs) {
      pick(entry);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bolt_rounded,
                size: 16,
                color: AppPalette.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Tambah Cepat',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w700,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            children: [
              for (var i = 0; i < top.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _buildQuickAddChip(trxProvider, top[i].key, top[i].value),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAddChip(
    TransactionProvider trxProvider,
    ServiceCategory category,
    ServiceProduct product,
  ) {
    final unit = TransactionProvider.displayUnit(product.unit);
    final inCart = trxProvider.cartItems
        .where((i) => i.productId == product.id)
        .fold<double>(0, (sum, i) => sum + i.qty);
    final selected = inCart > 0;
    final minOrder = product.minimalOrder;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: selected
            ? () => _handleQuickRemove(trxProvider, product)
            : () => _handleQuickAdd(trxProvider, category, product),
        child: Container(
          padding: const EdgeInsets.all(10),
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
          child: Row(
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
                child: Image.asset(
                  product.iconPath,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.local_laundry_service_rounded,
                    color: AppPalette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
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
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: AppFont.w800,
                          color: AppPalette.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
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
                    const SizedBox(height: 4),
                    Row(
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
                            '${minOrder != null && minOrder > 0 ? '  ·  Min ${TransactionProvider.formatServiceQty(minOrder)} $unit' : ''}',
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
                    const SizedBox(height: 6),
                    Text(
                      '${_currencyFormatter.format(product.price)} / $unit',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: AppPalette.primary,
                      ),
                    ),
                    if (product.minimalOrder != null &&
                        product.minimalOrder! > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Min. order ${TransactionProvider.formatServiceQty(product.minimalOrder!)} $unit',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.add_circle_rounded,
                size: 28,
                color: AppPalette.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleQuickRemove(
    TransactionProvider trxProvider,
    ServiceProduct product,
  ) {
    // Ketuk layanan yang sudah tercentang untuk membatalkan pilihan.
    HapticFeedback.selectionClick();
    final indexes = <int>[
      for (var i = 0; i < trxProvider.cartItems.length; i++)
        if (trxProvider.cartItems[i].productId == product.id) i,
    ];
    // Hapus dari index terbesar agar index yang lebih kecil tidak bergeser.
    for (final index in indexes.reversed) {
      trxProvider.removeCartItem(index);
    }
  }

  Future<void> _handleQuickAdd(
    TransactionProvider trxProvider,
    ServiceCategory category,
    ServiceProduct product,
  ) async {
    // Satu layanan cepat hanya boleh ditambahkan sekali; klik berikutnya
    // tidak menambah jumlah cucian.
    final alreadyInCart = trxProvider.cartItems.any(
      (i) => i.productId == product.id,
    );
    if (alreadyInCart) {
      CustomToast.show(context, message: '${product.name} sudah dipilih');
      return;
    }
    HapticFeedback.selectionClick();
    final defaultQty =
        (product.minimalOrder != null && product.minimalOrder! > 0)
        ? product.minimalOrder!
        : 1.0;
    try {
      trxProvider.addServiceToCart(
        categoryName: category.name,
        serviceName: product.name,
        price: product.price,
        qty: defaultQty,
        duration: product.duration,
        durationUnit: product.durationUnit,
        unit: product.unit,
        iconPath: product.iconPath,
        minimalOrder: product.minimalOrder,
        productId: product.id,
      );
    } on ArgumentError catch (e) {
      if (!mounted) return;
      CustomToast.show(context, message: e.message.toString(), isError: true);
      return;
    }

    await ServiceUsageTracker.record(product.id);
    if (!mounted) return;
    setState(() {
      _usageCounts[product.id] = (_usageCounts[product.id] ?? 0) + 1;
      _recentServiceIds = [
        product.id,
        ..._recentServiceIds.where((id) => id != product.id),
      ];
    });
    CustomToast.show(context, message: '${product.name} ditambahkan');
  }

  Widget _buildDetailOrderCard(TransactionProvider trxProvider, customer) {
    final items = trxProvider.cartItems;
    final canAdd = !_isPaidEditMode && customer != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE5E8EE)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Detail Order',
                style: TextStyle(
                  fontWeight: AppFont.w800,
                  fontSize: 15,
                  color: AppPalette.ink,
                ),
              ),
              if (items.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${items.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: AppFont.w800,
                      color: AppPalette.primary,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (canAdd && _canEditDetail)
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ServiceSelectionScreen(),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 16, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'Tambah',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: AppFont.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            _buildEmptyOrderTicket()
          else
            Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: Color(0xFFEEF0F4)),
                  _buildCartItem(items[i], i, trxProvider),
                ],
              ],
            ),
        ],
      ),
    );
  }

  // ── FIX: handle asset lokal & URL network ──
  Widget _buildItemImage(String iconPath) {
    final isNetwork =
        iconPath.startsWith('http://') || iconPath.startsWith('https://');

    if (isNetwork) {
      return AppCachedNetworkImage(
        imageUrl: iconPath,
        width: 28,
        height: 28,
        fit: BoxFit.cover,
        errorWidget: const Icon(
          Icons.local_laundry_service,
          size: 28,
          color: AppPalette.primary,
        ),
      );
    }

    return Image.asset(
      iconPath,
      width: 28,
      height: 28,
      errorBuilder: (_, _, _) => const Icon(
        Icons.local_laundry_service,
        size: 28,
        color: AppPalette.primary,
      ),
    );
  }

  Widget _buildCartItem(
    CartItem item,
    int index,
    TransactionProvider provider,
  ) {
    final qtyText =
        '${TransactionProvider.formatServiceQty(item.qty)} ${TransactionProvider.displayUnit(item.unit)}';
    return InkWell(
      onTap: _canEditDetail
          ? () => _showEditQtyBottomSheet(item, index, provider)
          : null,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: _buildItemImage(item.iconPath),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.serviceName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: AppFont.w800,
                      fontSize: 14,
                      height: 1.25,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$qtyText × ${_currencyFormatter.format(item.price)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _currencyFormatter.format(item.subtotal),
                        style: const TextStyle(
                          fontWeight: AppFont.w900,
                          fontSize: 14,
                          color: AppPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: AppPalette.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.edit_rounded,
                size: 14,
                color: AppPalette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _normalizeDecimalInput(String text) {
    return text.replaceAll(',', '.');
  }

  String _formatQtyValue(double value, bool isWholeNumberUnit) {
    if (isWholeNumberUnit) return value.round().toString();
    if (value % 1 == 0) return value.toStringAsFixed(0);
    return value
        .toStringAsFixed(_OrderScreenState._maxDecimalDigits)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  bool _isValidQtyText(String text, bool isWholeNumberUnit) {
    if (text.isEmpty) return true;
    final normalized = _normalizeDecimalInput(text);
    if (isWholeNumberUnit) {
      return RegExp(
        '^\\d{0,${_OrderScreenState._maxIntegerDigits}}\$',
      ).hasMatch(normalized);
    }
    return RegExp(
      '^\\d{0,${_OrderScreenState._maxIntegerDigits}}(\\.\\d{0,${_OrderScreenState._maxDecimalDigits}})?\$',
    ).hasMatch(normalized);
  }

  Widget _buildQtyActionButton({required IconData icon, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: onTap == null ? Colors.grey.shade100 : AppPalette.primarySoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: onTap == null
                ? Colors.grey.shade200
                : AppPalette.primaryBorder,
          ),
        ),
        child: Icon(
          icon,
          size: 22,
          color: onTap == null ? Colors.grey.shade400 : AppPalette.primary,
        ),
      ),
    );
  }

  void _handleQtyAdjustment({
    required CartItem item,
    required int index,
    required TransactionProvider provider,
    required double nextQty,
    bool fromInput = false,
  }) {
    if (nextQty <= 0) {
      if (_isPaidEditMode) {
        CustomToast.show(
          context,
          message: 'Pesanan lunas tidak bisa menghapus layanan',
          isError: true,
        );
        return;
      }
      _showDeleteDialog(item, index, provider);
      return;
    }

    try {
      provider.updateCartItemQuantity(index, nextQty);
    } catch (e) {
      CustomToast.show(context, message: e.toString(), isError: true);
      return;
    }

    if (fromInput) {
      CustomToast.show(context, message: 'Qty layanan diperbarui');
    }
  }

  Widget _buildParfumSection(
    ParfumProvider parfumProvider,
    TransactionProvider trxProvider,
  ) {
    final selectedParfum = _resolveSelectedParfum(parfumProvider, trxProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            RichText(
              text: const TextSpan(
                children: [
                  TextSpan(
                    text: 'Pilih Parfum ',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  TextSpan(
                    text: '(opsional)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w400,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _showAddParfumModal,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFE9ECF1)),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: AppPalette.primary,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _showParfumBottomSheet(parfumProvider, trxProvider),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selectedParfum?.nama ?? 'Pilih Parfum',
                    style: TextStyle(
                      color: selectedParfum == null
                          ? Colors.grey
                          : AppPalette.ink,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Parfum? _resolveSelectedParfum(
    ParfumProvider parfumProvider,
    TransactionProvider trxProvider,
  ) {
    final selectedId = trxProvider.selectedParfumId?.trim();
    final selectedName = trxProvider.selectedParfum?.nama.trim().toLowerCase();

    return parfumProvider.parfums.where((parfum) {
      final idMatches =
          selectedId != null &&
          selectedId.isNotEmpty &&
          parfum.id == selectedId;
      final nameMatches =
          selectedName != null &&
          selectedName.isNotEmpty &&
          parfum.nama.trim().toLowerCase() == selectedName;
      return idMatches || nameMatches;
    }).firstOrNull;
  }

  Widget _buildBottomAction(TransactionProvider provider) {
    final hasCustomer = provider.selectedCustomer != null;
    final hasItems = provider.cartItems.isNotEmpty;
    final estimasiTotal = _isEditMode
        ? provider.grandTotal
        : provider.subtotalRaw;
    final buttonLabel = _resolveBottomButtonLabel(
      hasCustomer: hasCustomer,
      hasItems: hasItems,
    );
    final totalLabel = hasItems ? 'Estimasi Total' : 'Total Pesanan';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasItems) ...[
              if (provider.discountAmount > 0)
                _buildSummaryRow(
                  'Diskon',
                  '- ${_currencyFormatter.format(provider.discountAmount)}',
                ),
              const SizedBox(height: 8),
            ],
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFEEF0F4))),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    totalLabel.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: AppFont.w800,
                      letterSpacing: 0.8,
                      color: AppPalette.muted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _currencyFormatter.format(estimasiTotal),
                    style: const TextStyle(
                      fontWeight: AppFont.w900,
                      fontSize: 20,
                      height: 1,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: AppPalette.primary.withValues(alpha: 0.28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => _onBottomPressed(provider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    buttonLabel,
                    style: const TextStyle(
                      fontWeight: AppFont.w800,
                      color: Colors.white,
                      fontSize: 14,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppPalette.muted),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w600,
              color: AppPalette.ink,
            ),
          ),
        ],
      ),
    );
  }

  String _resolveBottomButtonLabel({
    required bool hasCustomer,
    required bool hasItems,
  }) {
    if (_isEditMode) return 'SIMPAN PERUBAHAN';
    if (_step < 1) return 'LANJUT';
    if (!hasCustomer) return 'PILIH PELANGGAN';
    if (!hasItems) return 'TAMBAH LAYANAN';
    return 'LANJUTKAN PEMBAYARAN';
  }

  void _onBottomPressed(TransactionProvider provider) {
    if (!_isEditMode && _step < 1) {
      _goNext(provider);
      return;
    }
    _handleBottomAction(provider);
  }

  void _handleBottomAction(TransactionProvider provider) {
    if (_isEditMode) {
      _onSimpanPerubahan(provider);
      return;
    }

    if (provider.selectedCustomer == null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CustomerSelectionScreen()),
      );
      return;
    }

    if (provider.cartItems.isEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ServiceSelectionScreen()),
      );
      return;
    }

    _onLanjutkanPembayaran(provider);
  }

  Future<void> _showEditQtyBottomSheet(
    CartItem item,
    int index,
    TransactionProvider provider,
  ) async {
    final isWholeNumberUnit = TransactionProvider.isWholeNumberUnit(item.unit);
    final controller = TextEditingController(
      text: _formatQtyValue(item.qty, isWholeNumberUnit),
    );
    var currentQty = item.qty;

    final result = await showGeneralDialog<double>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Edit Qty',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) => AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        // Dialog ikut naik saat keyboard muncul supaya tombol SIMPAN tidak tertutup.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(dialogContext).bottom,
        ),
        child: MediaQuery.removeViewInsets(
          removeBottom: true,
          context: dialogContext,
          child: StatefulBuilder(
            builder: (context, setModalState) {
              void syncQty(double value) {
                final steppedDelta = isWholeNumberUnit ? value.sign : value;
                final maxQty = isWholeNumberUnit
                    ? _OrderScreenState._maxQty.floorToDouble()
                    : _OrderScreenState._maxQty;
                final rawNewVal = (currentQty + steppedDelta)
                    .clamp(0, maxQty)
                    .toDouble();
                currentQty = isWholeNumberUnit
                    ? rawNewVal.roundToDouble()
                    : rawNewVal;
                controller.text = _formatQtyValue(
                  currentQty,
                  isWholeNumberUnit,
                );
                controller.selection = TextSelection.fromPosition(
                  TextPosition(offset: controller.text.length),
                );
                setModalState(() {});
              }

              return Material(
                color: Colors.transparent,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.serviceName,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: AppFont.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Atur qty layanan dalam satuan ${TransactionProvider.displayUnit(item.unit)}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              InkWell(
                                onTap: () => Navigator.pop(dialogContext),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 20,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              _buildQtyActionButton(
                                icon: Icons.remove,
                                onTap: currentQty > 0
                                    ? () => syncQty(-1)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: controller,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    TextInputFormatter.withFunction((
                                      oldValue,
                                      newValue,
                                    ) {
                                      final normalized = _normalizeDecimalInput(
                                        newValue.text,
                                      );
                                      if (!_isValidQtyText(
                                        normalized,
                                        isWholeNumberUnit,
                                      )) {
                                        return oldValue;
                                      }
                                      if (normalized == newValue.text) {
                                        return newValue;
                                      }
                                      return TextEditingValue(
                                        text: normalized,
                                        selection: TextSelection.collapsed(
                                          offset: normalized.length,
                                        ),
                                      );
                                    }),
                                  ],
                                  textAlign: TextAlign.center,
                                  decoration: InputDecoration(
                                    labelText: 'Qty',
                                    suffixText: TransactionProvider.displayUnit(
                                      item.unit,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onChanged: (value) {
                                    final normalized = _normalizeDecimalInput(
                                      value,
                                    );
                                    final parsed = double.tryParse(normalized);
                                    if (parsed != null && parsed > 0) {
                                      currentQty = isWholeNumberUnit
                                          ? parsed.roundToDouble()
                                          : parsed;
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              _buildQtyActionButton(
                                icon: Icons.add,
                                onTap: () => syncQty(1),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _isPaidEditMode
                                      ? null
                                      : () {
                                          Navigator.pop(dialogContext);
                                          _showDeleteDialog(
                                            item,
                                            index,
                                            provider,
                                          );
                                        },
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(56),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    side: BorderSide(
                                      color: Colors.red.shade200,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    tapTargetSize: MaterialTapTargetSize.padded,
                                  ),
                                  child: const Text(
                                    'HAPUS',
                                    style: TextStyle(
                                      color: Colors.red,
                                      fontSize: 15,
                                      fontWeight: AppFont.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    final normalized = _normalizeDecimalInput(
                                      controller.text.trim(),
                                    );
                                    final parsed = double.tryParse(normalized);
                                    Navigator.pop(dialogContext, parsed);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppPalette.primary,
                                    minimumSize: const Size.fromHeight(56),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    tapTargetSize: MaterialTapTargetSize.padded,
                                    elevation: 0,
                                  ),
                                  child: const Text(
                                    'SIMPAN',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: AppFont.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );

    if (!mounted || result == null) return;
    _handleQtyAdjustment(
      item: item,
      index: index,
      provider: provider,
      nextQty: result,
      fromInput: true,
    );
  }

  Widget _buildEmptyOrderTicket() {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              MascotAssets.emptyProduk,
              height: 120,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.local_laundry_service_rounded,
                color: AppPalette.primary,
                size: 40,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Belum ada layanan',
              style: TextStyle(
                color: AppPalette.ink,
                fontSize: 14,
                fontWeight: AppFont.w800,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tambahkan layanan untuk memulai pesanan',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppPalette.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required Widget child,
    Widget? action,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppPalette.primaryBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9B1229).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: AppFont.w800,
                  fontSize: 15,
                  color: AppPalette.ink,
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  void _onLanjutkanPembayaran(TransactionProvider provider) {
    final validationError = provider.validateOrderData();
    if (validationError != null) {
      CustomToast.show(context, message: validationError, isError: true);
      return;
    }

    provider.resetPaymentDraft();
    provider.setPendingOrder(dpAmount: 0.0, isPaid: false);
    Navigator.pushNamed(context, '/payment');
  }

  Future<void> _onSimpanPerubahan(TransactionProvider provider) async {
    final validationError = provider.validateOrderData();
    if (validationError != null) {
      CustomToast.show(context, message: validationError, isError: true);
      return;
    }

    final isLunas = provider.currentDetail?.paymentStatus == 'Lunas';
    final result = await provider.updateTransaction(
      widget.editTransactionId!,
      isLunas: isLunas,
    );
    if (!mounted) return;
    CustomToast.show(
      context,
      message: result['message'] ?? '',
      isError: result['success'] != true,
    );
    if (result['success'] == true) {
      provider.endOrder();
      Navigator.pop(context);
    }
  }

  void _showDeleteDialog(
    CartItem item,
    int index,
    TransactionProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Item'),
        content: Text(
          'Hapus ${item.categoryName} - ${item.serviceName} dari pesanan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('BATAL'),
          ),
          TextButton(
            onPressed: () {
              provider.removeCartItem(index);
              Navigator.pop(context);
            },
            child: const Text('HAPUS', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showParfumBottomSheet(
    ParfumProvider parfumProvider,
    TransactionProvider trxProvider,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ParfumSelectionBottomSheet(
        parfumProvider: parfumProvider,
        trxProvider: trxProvider,
      ),
    );
  }

  void _showAddParfumModal() {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        backgroundColor: Colors.transparent,
        child: const ModalAddParfum(),
      ),
    );
  }
}
