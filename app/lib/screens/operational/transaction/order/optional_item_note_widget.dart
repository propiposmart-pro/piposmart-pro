import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/item_provider.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'item_selection_page.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/ticket_shell.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';

class OptionalItemsNotesWidget extends StatefulWidget {
  final bool showItems;
  final bool showNotes;

  const OptionalItemsNotesWidget({
    super.key,
    this.showItems = true,
    this.showNotes = true,
  });

  @override
  State<OptionalItemsNotesWidget> createState() =>
      _OptionalItemsNotesWidgetState();
}

class _OptionalItemsNotesWidgetState extends State<OptionalItemsNotesWidget> {
  static const _primary = AppPalette.primary;
  static const _primaryLight = AppPalette.primarySoft;
  static const _textDark = Color(0xFF1F2937);
  static const _textMuted = Color(0xFF6B7280);

  final TextEditingController _notesController = TextEditingController();
  final Map<String, TextEditingController> _qtyControllers = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final trxProvider = context.read<TransactionProvider>();
      _notesController.text = trxProvider.notes;
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _qtyControllerKey(String serviceName, String id) =>
      '$serviceName::$id';

  TextEditingController _getQtyController(
    String serviceName,
    String id,
    int qty,
  ) {
    final key = _qtyControllerKey(serviceName, id);
    if (!_qtyControllers.containsKey(key)) {
      _qtyControllers[key] = TextEditingController(text: '$qty');
    }
    return _qtyControllers[key]!;
  }

  void _disposeScopeControllers(String serviceName) {
    final prefix = '$serviceName::';
    final keys = _qtyControllers.keys
        .where((key) => key.startsWith(prefix))
        .toList();
    for (final key in keys) {
      _qtyControllers.remove(key)?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final trxProvider = context.watch<TransactionProvider>();
    final itemProvider = context.watch<ItemProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showItems) _buildItemSection(trxProvider, itemProvider),
        if (widget.showItems && widget.showNotes) const SizedBox(height: 24),
        if (widget.showNotes) _buildNotesSection(trxProvider),
      ],
    );
  }

  Widget _buildItemSection(
    TransactionProvider provider,
    ItemProvider itemProvider,
  ) {
    final itemsByService = provider.optionalItemsByService;
    final allEmpty =
        itemsByService.isEmpty ||
        itemsByService.values.every((list) => list.isEmpty);
    final totalItems = itemsByService.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    final Widget itemContent = allEmpty
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 26),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD9DEE7)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1B2A41).withValues(alpha: 0.07),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F6F9),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.checkroom_rounded,
                    size: 24,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Belum ada item',
                  style: TextStyle(
                    color: AppPalette.ink,
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tambahkan item cucian dengan tombol + di atas.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                ),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...itemsByService.entries.map((entry) {
                final serviceName = entry.key;
                final items = entry.value;
                if (items.isEmpty) return const SizedBox.shrink();

                final isGlobal = serviceName == '__global__';
                final showLabel = serviceName != '__edit__';
                final labelText = isGlobal ? 'Item Tambahan' : serviceName;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showLabel) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12, top: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${labelText.toUpperCase()}  ·  ${items.length}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  letterSpacing: 0.8,
                                  fontWeight: AppFont.w800,
                                  color: _textMuted,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                _disposeScopeControllers(serviceName);
                                if (isGlobal) {
                                  provider.clearGlobalOptionalItems();
                                } else {
                                  provider.clearOptionalItemsForService(
                                    serviceName,
                                  );
                                }
                              },
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'Hapus semua',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: AppFont.w700,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                            ),
                            if (!isGlobal) ...[
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: () => _showItemSelectionPage(
                                  context,
                                  serviceName: serviceName,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    '+ Tambah',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: AppFont.w800,
                                      color: _primary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFD9DEE7)),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF1B2A41,
                            ).withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                color: Color(0xFFEEF0F4),
                              ),
                            _buildItemCard(
                              provider,
                              itemProvider,
                              serviceName,
                              items[i].id,
                              items[i].name,
                              items[i].qty,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              }),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.checkroom_rounded,
                  size: 16,
                  color: _primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: const TextSpan(
                    children: [
                      TextSpan(
                        text: 'Item yang dicuci ',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                      TextSpan(
                        text: '(optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w400,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!allEmpty)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F2F5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$totalItems item',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: AppFont.w800,
                      color: _textDark,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showItemSelectionPage(context),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFD9DEE7)),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: _primary,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        itemContent,
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildScopeActionButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFD9DEE7)),
        ),
        child: Icon(icon, color: _primary, size: 15),
      ),
    );
  }

  static const _itemImageMap = <String, String>{
    'baju': 'assets/icons/ic_baju.webp',
    'celana': 'assets/images/layanan/Celana.webp',
    'handuk': 'assets/images/layanan/Handuk.webp',
    'selimut': 'assets/images/layanan/selimut.webp',
    'jas': 'assets/images/layanan/Jas.webp',
    'kaos kaki': 'assets/images/layanan/Kaos Kaki.webp',
    'kaos': 'assets/images/layanan/kaos.webp',
    'kemeja': 'assets/images/layanan/Kemeja.webp',
    'jaket': 'assets/images/layanan/jaket.webp',
    'rok': 'assets/images/layanan/rok.webp',
    'bantal': 'assets/images/layanan/bantal.webp',
    'bed cover': 'assets/images/layanan/bed cover.webp',
    'bedcover': 'assets/images/layanan/bed cover.webp',
    'sprei': 'assets/images/layanan/bed cover.webp',
    'karpet': 'assets/images/layanan/Karpet.webp',
    'tirai': 'assets/images/layanan/tirai.webp',
    'sajadah': 'assets/images/layanan/sajadah.webp',
    'sepatu': 'assets/images/layanan/snikers.webp',
  };

  Widget _itemImageFor(String name) {
    final key = name.toLowerCase().trim();
    String? path;
    for (final entry in _itemImageMap.entries) {
      if (key.contains(entry.key)) {
        path = entry.value;
        break;
      }
    }
    const fallback = Icon(
      Icons.local_laundry_service_rounded,
      size: 20,
      color: _textMuted,
    );
    if (path == null) return fallback;
    return AppAssetImage(path, fit: BoxFit.contain, errorWidget: fallback);
  }

  Widget _buildItemCard(
    TransactionProvider provider,
    ItemProvider itemProvider,
    String serviceName,
    String id,
    String name,
    int qty,
  ) {
    final resolvedName = _resolveItemName(id, name, itemProvider);
    final controllerKey = _qtyControllerKey(serviceName, id);
    final TextEditingController qtyController = _getQtyController(
      serviceName,
      id,
      qty,
    );

    if (!qtyController.value.composing.isValid &&
        qtyController.text != '$qty') {
      final parsed = int.tryParse(qtyController.text);
      if (parsed == null || parsed <= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          qtyController.text = '$qty';
          qtyController.selection = TextSelection.collapsed(
            offset: '$qty'.length,
          );
        });
      }
    }

    void setQty(int next) {
      qtyController.text = '$next';
      qtyController.selection = TextSelection.collapsed(offset: '$next'.length);
    }

    Widget stepBtn(IconData icon, bool enabled, VoidCallback onTap) {
      return GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled ? _primary : const Color(0xFFF0F2F5),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 15,
            color: enabled ? Colors.white : const Color(0xFFB8BFCC),
          ),
        ),
      );
    }

    return SizedBox(
      height: 68,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F6F9),
              borderRadius: BorderRadius.circular(11),
            ),
            child: _itemImageFor(resolvedName),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _toTitle(resolvedName),
              style: const TextStyle(
                fontSize: 14,
                height: 1.25,
                fontWeight: AppFont.w800,
                color: _textDark,
              ),
            ),
          ),
          const SizedBox(width: 12),
          stepBtn(Icons.remove_rounded, qty > 1, () {
            provider.decrementOptionalItemQuantity(
              id,
              serviceName: serviceName,
            );
            setQty(qty - 1);
          }),
          const SizedBox(width: 8),
          SizedBox(
            width: 56,
            child: TextField(
              controller: qtyController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w800,
                color: _textDark,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (value) {
                final parsed = int.tryParse(value);
                if (parsed != null && parsed > 0) {
                  provider.updateOptionalItemQuantity(
                    id,
                    parsed,
                    serviceName: serviceName,
                  );
                }
              },
              onSubmitted: (value) {
                final parsed = int.tryParse(value);
                if (parsed == null || parsed <= 0) setQty(qty);
              },
            ),
          ),
          const SizedBox(width: 8),
          stepBtn(Icons.add_rounded, true, () {
            provider.incrementOptionalItemQuantity(
              id,
              serviceName: serviceName,
            );
            setQty(qty + 1);
          }),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              _qtyControllers.remove(controllerKey)?.dispose();
              provider.removeOptionalItem(id, serviceName: serviceName);
            },
            child: const Padding(
              padding: EdgeInsets.only(left: 8, right: 4),
              child: Icon(Icons.close_rounded, size: 17, color: _textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesSection(TransactionProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: const TextSpan(
            children: [
              TextSpan(
                text: 'Keterangan ',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: AppFont.w600,
                  color: Colors.black87,
                ),
              ),
              TextSpan(
                text: '(optional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w400,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: _notesController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: "Contoh: Celana Merah Luntur",
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              contentPadding: const EdgeInsets.all(16),
              counterText: '',
            ),
            maxLength: 200,
            style: const TextStyle(fontSize: 14, color: Colors.black87),
            onChanged: (value) {
              provider.setNotes(value);
              setState(() {});
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${_notesController.text.length}/200 karakter',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  void _showItemSelectionPage(BuildContext context, {String? serviceName}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ItemSelectionPage(serviceName: serviceName),
      ),
    );
  }

  String _resolveItemName(String id, String rawName, ItemProvider provider) {
    final itemId = id.trim();
    final name = rawName.trim();
    final shouldLookup =
        name.isEmpty ||
        name == itemId ||
        name.toLowerCase() == itemId.toLowerCase();

    if (!shouldLookup) return name;

    final normalizedItemId = itemId.toLowerCase();
    final master = provider.items.where((masterItem) {
      return masterItem.id.trim().toLowerCase() == normalizedItemId;
    }).toList();

    if (master.isNotEmpty && master.first.nama.trim().isNotEmpty) {
      return master.first.nama.trim();
    }

    return name.isNotEmpty ? name : itemId;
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
}
