import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'dart:async';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

part 'inventory_update_stock_part.dart';

part 'widgets/inventory_update_stock_sheets.dart';

class InventoryUpdateStockScreen extends StatefulWidget {
  const InventoryUpdateStockScreen({super.key, this.initialItemID});

  final String? initialItemID;
  @override
  State<InventoryUpdateStockScreen> createState() =>
      _InventoryUpdateStockScreenState();
}

class _InventoryUpdateStockScreenState
    extends State<InventoryUpdateStockScreen> {
  final _search = TextEditingController();
  final Map<String, GlobalKey> _categoryChipKeys = {};
  String? _categoryID;
  bool _openedInitialItem = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<InventoryProvider>();
      await provider.fetchOverview();
      if (!mounted || widget.initialItemID == null || _openedInitialItem) {
        return;
      }
      final matches = provider.items.where(
        (item) => item['id']?.toString() == widget.initialItemID,
      );
      if (matches.isNotEmpty) {
        _openedInitialItem = true;
        await _editDraft(matches.first);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Builder(builder: _buildContent);

  Widget _confirmationRow(
    String label,
    String value, {
    Color valueColor = AppPalette.ink,
    bool emphasized = false,
  }) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppPalette.muted),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          fontSize: emphasized ? 16 : 13,
          fontWeight: emphasized ? AppFont.w800 : AppFont.w700,
          color: valueColor,
        ),
      ),
    ],
  );

  Widget _inputUnitOption(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? Colors.white : Colors.transparent,
    borderRadius: BorderRadius.circular(7),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x10000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: selected ? AppPalette.primary : AppPalette.muted,
            fontWeight: selected ? AppFont.w700 : AppFont.w600,
          ),
        ),
      ),
    ),
  );

  Widget _typeOption({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: double.infinity,
        alignment: Alignment.center,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 150),
          style: TextStyle(
            fontSize: 11,
            fontWeight: AppFont.w700,
            color: selected ? color : AppPalette.muted,
          ),
          child: Text(label),
        ),
      ),
    ),
  );

  String _qty(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
}

Widget _back(BuildContext context) => InkWell(
  onTap: () => Navigator.pop(context),
  child: Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE9EAEC)),
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.chevron_left_rounded, size: 24),
  ),
);
