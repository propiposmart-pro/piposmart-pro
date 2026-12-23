part of '../membership_screen.dart';

/// Lembar checkout: ringkasan pembelian, info konversi upgrade, dan pilihan
/// metode bayar beserta harganya. Mengembalikan metode yang dipilih.
class _CheckoutSheet extends StatefulWidget {
  final String planName;
  final int months;
  final int bonusMonths;
  final DateTime estimatedEnd;
  final DateFormat dateFmt;
  final String? upgradeNote;
  final int extraDays;
  final List<_PayOption> options;
  final String storeName;
  final int walletBalance;

  const _CheckoutSheet({
    required this.planName,
    required this.months,
    required this.bonusMonths,
    required this.estimatedEnd,
    required this.dateFmt,
    required this.upgradeNote,
    this.extraDays = 0,
    required this.options,
    required this.storeName,
    this.walletBalance = 0,
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  late _PayMethod _method = widget.options.first.method;

  _PayOption get _selected =>
      widget.options.firstWhere((o) => o.method == _method);

  _PayOption _selectedOr(_PayMethod m) =>
      widget.options.firstWhere((o) => o.method == m);

  bool _walletShort(_PayOption o) =>
      o.method == _PayMethod.wallet && widget.walletBalance < o.price;

  String _idr(num v) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(v);

  (IconData, String, String) _describe(_PayMethod m) => switch (m) {
    _PayMethod.wallet => (
      Icons.account_balance_wallet_rounded,
      'Saldo · ${_idr(widget.walletBalance)}',
      _walletShort(_selectedOr(m))
          ? 'Kurang ${_idr(_selectedOr(m).price - widget.walletBalance)}. Top up dulu, lalu bayar dari saldo.'
          : 'Potong saldo, aktif seketika.',
    ),
    _PayMethod.store => (
      Icons.shop_rounded,
      widget.storeName,
      'Bayar dengan akun ${widget.storeName}. Aktif seketika.',
    ),
    _PayMethod.duitku => (
      Icons.qr_code_2_rounded,
      'QRIS, Virtual Account, e-wallet',
      'Lewat Duitku. Aktif otomatis setelah pembayaran berhasil.',
    ),
    _PayMethod.manual => (
      Icons.account_balance_rounded,
      'Transfer bank manual',
      'Ditambah kode unik. Aktif setelah bukti diverifikasi admin.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final total = widget.months + widget.bonusMonths;
    final selected = _selected;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E5EA),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ringkasan pembelian',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                  color: _kInk,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _summaryRow('Paket', widget.planName),
                    _summaryRow(
                      'Durasi',
                      widget.bonusMonths > 0
                          ? '${widget.months} bulan + ${widget.bonusMonths} bonus'
                          : '${widget.months} bulan',
                    ),
                    if (widget.extraDays > 0)
                      _summaryRow(
                        'Dari sisa paket lama',
                        '+${widget.extraDays} hari',
                      ),
                    _summaryRow(
                      'Aktif sampai',
                      '± ${widget.dateFmt.format(widget.estimatedEnd)}',
                    ),
                  ],
                ),
              ),
              if (widget.upgradeNote != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppPalette.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.upgrade_rounded,
                        color: AppPalette.success,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.upgradeNote!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: _kInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'Metode pembayaran',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: AppFont.w800,
                  color: _kInk,
                ),
              ),
              const SizedBox(height: 10),
              for (final o in widget.options) ...[
                _methodTile(o),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              Text(
                'Total $total bulan',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: _kMuted),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, _method),
                  child: Text(
                    _walletShort(selected)
                        ? 'Top up saldo'
                        : selected.method == _PayMethod.wallet
                        ? 'Bayar ${selected.priceLabel} dari saldo'
                        : selected.method == _PayMethod.manual
                        ? 'Buat order transfer ${selected.priceLabel}'
                        : 'Bayar ${selected.priceLabel}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w800,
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

  Widget _summaryRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: _kMuted)),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: AppFont.w700,
            color: _kInk,
          ),
        ),
      ],
    ),
  );

  Widget _methodTile(_PayOption o) {
    final on = o.method == _method;
    final (icon, title, detail) = _describe(o.method);
    return Material(
      color: on ? AppPalette.primary.withValues(alpha: 0.05) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _method = o.method),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on ? AppPalette.primary : _kLine,
              width: on ? 1.8 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: _kInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: _kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: _kMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                o.priceLabel,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w800,
                  color: _kInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
