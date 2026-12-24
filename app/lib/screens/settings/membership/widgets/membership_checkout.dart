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
  final Color accent;
  final RemainderQuote? remainder;
  final String fromPlanName;
  final int newDays;
  final int carryDays;
  final int? normalPrice;
  final String outletName;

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
    this.accent = AppPalette.primary,
    this.remainder,
    this.fromPlanName = '',
    this.newDays = 0,
    this.carryDays = 0,
    this.normalPrice,
    this.outletName = '-',
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  // Upgrade sisa masa aktif dipilih lebih dulu karena bayarnya lebih ringan.
  late bool _remainder = widget.remainder != null && _remainderOpts.isNotEmpty;
  late _PayMethod _method = _opts.first.method;

  List<_PayOption> get _remainderOpts {
    final r = widget.remainder;
    if (r == null) return const [];
    return [
      for (final o in widget.options)
        if (o.method == _PayMethod.wallet ||
            o.method == _PayMethod.manual ||
            (o.method == _PayMethod.duitku && r.amount >= 10000))
          _PayOption(
            method: o.method,
            price: r.amount.toDouble(),
            priceLabel: _idr(r.amount),
          ),
    ];
  }

  List<_PayOption> get _opts => _remainder ? _remainderOpts : widget.options;

  _PayOption get _selected =>
      _opts.firstWhere((o) => o.method == _method, orElse: () => _opts.first);

  _PayOption _selectedOr(_PayMethod m) =>
      _opts.firstWhere((o) => o.method == m, orElse: () => _opts.first);

  void _setMode(bool remainder) => setState(() {
    _remainder = remainder;
    if (!_opts.any((o) => o.method == _method)) _method = _opts.first.method;
  });

  Widget _modeTile({
    required bool on,
    required String title,
    required String detail,
    required String price,
    required VoidCallback onTap,
  }) {
    final accent = widget.accent;
    return Material(
      color: on ? accent.withValues(alpha: 0.06) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on ? accent : _kLine,
              width: on ? 1.6 : 1.1,
            ),
          ),
          child: Row(
            children: [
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
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: _kMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                price,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w900,
                  color: _kInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Harga normal hanya tampil bila ada potongan nyata (bukan mode bayar
  /// selisih upgrade).
  int? get _normal {
    final n = widget.normalPrice;
    if (_remainder || n == null || n <= _selected.price) return null;
    return n;
  }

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
      'Saldo',
      _walletShort(_selectedOr(m))
          ? 'Saldo ${_idr(widget.walletBalance)}, kurang ${_idr(_selectedOr(m).price - widget.walletBalance)}'
          : 'Saldo ${_idr(widget.walletBalance)} · aktif seketika',
    ),
    _PayMethod.store => (
      Icons.shop_rounded,
      widget.storeName,
      'Aktif seketika',
    ),
    _PayMethod.duitku => (
      Icons.qr_code_2_rounded,
      'QRIS, Virtual Account, e-wallet',
      'Pembayaran online · aktif otomatis setelah bayar',
    ),
    _PayMethod.manual => (
      Icons.account_balance_rounded,
      'Transfer bank manual',
      'Ada kode unik · aktif setelah diverifikasi admin',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final short = _walletShort(selected);
    final cta = short
        ? 'Top up saldo'
        : selected.method == _PayMethod.manual
        ? 'Buat order transfer'
        : 'Bayar sekarang';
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
              if (widget.remainder != null && _remainderOpts.isNotEmpty) ...[
                const Text(
                  'Pilih cara upgrade',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: AppFont.w800,
                    color: _kInk,
                  ),
                ),
                const SizedBox(height: 10),
                _modeTile(
                  on: _remainder,
                  title: 'Upgrade sisa masa aktif',
                  detail:
                      'Bayar selisih saja, ${widget.planName} sampai '
                      '${widget.remainder!.expiresAt == null ? '-' : widget.dateFmt.format(widget.remainder!.expiresAt!)}',
                  price: _idr(widget.remainder!.amount),
                  onTap: () => _setMode(true),
                ),
                const SizedBox(height: 8),
                _modeTile(
                  on: !_remainder,
                  title: 'Upgrade + perpanjang',
                  detail:
                      '${widget.planName} ${widget.bonusMonths > 0 ? '${widget.months} + ${widget.bonusMonths}' : '${widget.months}'} bulan'
                      '${widget.extraDays > 0 ? ' + ${widget.extraDays} hari' : ''}, sampai ± ${widget.dateFmt.format(widget.estimatedEnd)}',
                  price: widget.options.first.priceLabel,
                  onTap: () => _setMode(false),
                ),
                const SizedBox(height: 18),
              ],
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
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _summaryRow('Outlet', widget.outletName),
                    _summaryRow('Paket', widget.planName),
                    if (_remainder) ...[
                      _summaryRow(
                        'Sisa masa aktif',
                        '${widget.remainder!.remainingDays} hari',
                      ),
                      _summaryRow(
                        'Aktif sampai',
                        widget.remainder!.expiresAt == null
                            ? '-'
                            : '${widget.dateFmt.format(widget.remainder!.expiresAt!)} (tetap)',
                      ),
                    ] else ...[
                      _summaryRow(
                        'Durasi paket',
                        '${widget.bonusMonths > 0 ? '${widget.months} + ${widget.bonusMonths}' : '${widget.months}'} bulan · ${widget.newDays} hari',
                      ),
                      if (widget.carryDays > 0)
                        _summaryRow(
                          'Sisa membership sebelumnya',
                          '${widget.carryDays} hari',
                        ),
                      if (widget.extraDays > 0)
                        _summaryRow(
                          'Konversi sisa paket lama',
                          '+${widget.extraDays} hari',
                        ),
                      _summaryRow(
                        'Total masa aktif',
                        '${widget.newDays + widget.carryDays + widget.extraDays} hari',
                      ),
                      _summaryRow(
                        'Aktif sampai',
                        '± ${widget.dateFmt.format(widget.estimatedEnd)}',
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Divider(height: 1, color: _kLine),
                    ),
                    if (_normal != null) ...[
                      _summaryRow('Harga normal', _idr(_normal!)),
                      _summaryRow(
                        'Diskon',
                        '- ${_idr(_normal! - selected.price)}',
                        positive: true,
                      ),
                    ],
                    _summaryRow(
                      selected.method == _PayMethod.manual
                          ? 'Nominal pembayaran (+ kode unik)'
                          : 'Nominal pembayaran',
                      selected.priceLabel,
                      strong: true,
                    ),
                  ],
                ),
              ),
              if (widget.upgradeNote != null && !_remainder) ...[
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
              for (final o in _opts) ...[
                _methodTile(o),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 10),
              SizedBox(
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Color.lerp(
                      widget.accent,
                      Colors.black,
                      0.2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: () =>
                      Navigator.pop(context, (_method, _remainder)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          cta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                      ),
                      if (!short)
                        Text(
                          selected.priceLabel,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool strong = false,
    bool positive = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: strong ? 14 : 13,
            fontWeight: strong ? AppFont.w800 : AppFont.w500,
            color: strong ? _kInk : _kMuted,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: strong ? 16 : 13.5,
              fontWeight: strong ? AppFont.w900 : AppFont.w700,
              color: positive ? AppPalette.success : _kInk,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _methodTile(_PayOption o) {
    final on = o.method == _method;
    final short = _walletShort(o);
    final accent = widget.accent;
    final (icon, title, detail) = _describe(o.method);
    return Material(
      color: on ? accent.withValues(alpha: 0.06) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _method = o.method),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on ? accent : _kLine,
              width: on ? 1.6 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: on
                      ? accent.withValues(alpha: 0.12)
                      : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: on ? accent : _kInk),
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
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: short ? AppPalette.danger : _kMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: on ? accent : const Color(0xFFC9CDD3),
                    width: on ? 6 : 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
