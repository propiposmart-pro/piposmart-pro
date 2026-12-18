import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

/// Input uang tunai: nominal besar di atas, lalu pilihan cepat berbentuk pill.
/// Pilihan cepat = Uang Pas, saran pembulatan di atas total, dan Lainnya.
class CashCalculatorWidget extends StatefulWidget {
  final double grandTotal;
  final Function(double) onCashChanged;

  const CashCalculatorWidget({
    super.key,
    required this.grandTotal,
    required this.onCashChanged,
  });

  @override
  State<CashCalculatorWidget> createState() => _CashCalculatorWidgetState();
}

class _CashCalculatorWidgetState extends State<CashCalculatorWidget> {
  static const String _keyPas = 'pas';
  static const String _keyCustom = 'custom';

  final TextEditingController _cashController = TextEditingController();
  String _selected = _keyPas;
  double _cash = 0;

  @override
  void initState() {
    super.initState();
    _cash = widget.grandTotal;
    _cashController.text = _format(widget.grandTotal);
    Future.microtask(() {
      if (mounted) widget.onCashChanged(widget.grandTotal);
    });
  }

  @override
  void didUpdateWidget(CashCalculatorWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.grandTotal != widget.grandTotal && _selected == _keyPas) {
      _cash = widget.grandTotal;
      _cashController.text = _format(widget.grandTotal);
      widget.onCashChanged(widget.grandTotal);
    }
  }

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  String _format(double amount) =>
      CurrencyFormatter.formatInputToRupiah(amount.toInt().toString());

  void _pick(String key, double amount) {
    setState(() {
      _selected = key;
      _cash = amount;
      _cashController.text = _format(amount);
    });
    widget.onCashChanged(amount);
  }

  void _pickCustom() {
    setState(() {
      _selected = _keyCustom;
      _cash = 0;
      _cashController.clear();
    });
    widget.onCashChanged(0);
  }

  /// Saran nominal di atas total: pembulatan ke 10.000, 50.000, dan 100.000.
  List<double> _suggestions() {
    final total = widget.grandTotal;
    final values = <double>{50000.0, 100000.0};
    for (final step in [10000.0, 50000.0, 100000.0]) {
      final rounded = (total / step).ceil() * step;
      if (rounded > total) values.add(rounded);
    }
    final sorted = values.toList()..sort();
    // 2 pilihan + "Uang Pas" + "Lainnya" = 4 chip (2 kolom x 2 baris).
    return sorted.take(2).toList();
  }

  Widget _chip({
    required String keyName,
    required String label,
    required double amount,
    bool custom = false,
  }) {
    final selected = _selected == keyName;
    final fg = selected ? AppPalette.primary : Colors.grey.shade800;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: custom ? _pickCustom : () => _pick(keyName, amount),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppPalette.primary.withValues(alpha: 0.07)
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.primary : Colors.grey.shade300,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w800,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showCustom = _selected == _keyCustom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEEF0F4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Uang diterima',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w600,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                CurrencyFormatter.formatToRupiah(_cash),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
              if (showCustom) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _cashController,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      if (newValue.text.isEmpty) return newValue;
                      final formatted = CurrencyFormatter.formatInputToRupiah(
                        newValue.text,
                      );
                      return TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(
                          offset: formatted.length,
                        ),
                      );
                    }),
                  ],
                  decoration: InputDecoration(
                    hintText: 'Masukkan nominal',
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade400,
                    ),
                    prefixText: 'Rp ',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppPalette.primary,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: AppFont.w600,
                  ),
                  onChanged: (value) {
                    final amount = CurrencyFormatter.parseRupiahToDouble(value);
                    setState(() => _cash = amount);
                    widget.onCashChanged(amount);
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(
              Icons.flash_on_rounded,
              size: 18,
              color: AppPalette.primary,
            ),
            const SizedBox(width: 4),
            Text(
              'Pilihan cepat',
              style: TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w700,
                color: Colors.grey.shade800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _chipGrid([
          _chip(
            keyName: _keyPas,
            label: 'Uang Pas',
            amount: widget.grandTotal,
          ),
          for (final value in _suggestions())
            _chip(
              keyName: 'amt:${value.toInt()}',
              label: CurrencyFormatter.formatToRupiah(value),
              amount: value,
            ),
          _chip(
            keyName: _keyCustom,
            label: 'Lainnya',
            amount: 0,
            custom: true,
          ),
        ]),
      ],
    );
  }

  /// Pilihan cepat disusun 2 kolom dengan lebar sama.
  Widget _chipGrid(List<Widget> chips) {
    final rows = <Widget>[];
    for (var i = 0; i < chips.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      rows.add(
        Row(
          children: [
            Expanded(child: chips[i]),
            const SizedBox(width: 10),
            Expanded(
              child: i + 1 < chips.length ? chips[i + 1] : const SizedBox(),
            ),
          ],
        ),
      );
    }
    return Column(children: rows);
  }
}
