part of '../customer_deposit_history_screen.dart';

class CustomerDepositDetailScreen extends StatefulWidget {
  final Customer customer;
  final CustomerDepositLedgerEntry entry;

  const CustomerDepositDetailScreen({
    super.key,
    required this.customer,
    required this.entry,
  });

  @override
  State<CustomerDepositDetailScreen> createState() =>
      _CustomerDepositDetailScreenState();
}

class _CustomerDepositDetailScreenState
    extends State<CustomerDepositDetailScreen> {
  Customer get customer => widget.customer;
  CustomerDepositLedgerEntry get entry => widget.entry;
  Future<Map<String, dynamic>>? _adjustmentState;

  @override
  void initState() {
    super.initState();
    if (entry.entryType == 'TOP_UP' && entry.referenceId.isNotEmpty) {
      _adjustmentState = context
          .read<CustomerDepositProvider>()
          .adjustmentState(customer.id, entry.referenceId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTopUp = entry.entryType == 'TOP_UP';
    final adjustmentState = _adjustmentState;
    final isRefund = entry.entryType == 'REFUND';
    final isUsageReversal = entry.entryType == 'USAGE_REVERSAL';
    final isCorrection = entry.entryType == 'CORRECTION';
    final title = isCorrection
        ? 'Detail Koreksi'
        : isTopUp
        ? 'Detail Top Up'
        : isRefund
        ? 'Detail Pengembalian'
        : isUsageReversal
        ? 'Detail Pembatalan Pemakaian'
        : 'Detail Pemakaian';
    final balanceDelta = _balanceDelta;
    final cashDelta = entry.paidAmount;
    final color = balanceDelta > 0
        ? AppPalette.success
        : balanceDelta < 0
        ? AppPalette.danger
        : AppPalette.muted;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppPageBar(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
        children: [
          _buildTransactionHero(title, balanceDelta),
          const SizedBox(height: 14),
          _buildCashCard(cashDelta),
          const SizedBox(height: 14),
          _buildTransactionSummary(context, color),
          if (adjustmentState != null)
            FutureBuilder<Map<String, dynamic>>(
              future: adjustmentState,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _adjustmentLoadError();
                }
                final state = snapshot.data;
                if (state == null) return const SizedBox.shrink();
                return _buildTopUpTimeline(state);
              },
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isTopUp &&
                  entry.referenceId.isNotEmpty &&
                  context.watch<AuthProvider>().isOwnerOrAdmin) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final changed = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CustomerDepositAdjustmentScreen(
                            customer: customer,
                            topupId: entry.referenceId,
                          ),
                        ),
                      );
                      if (changed == true && context.mounted) {
                        Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('KOREKSI / REFUND'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (isTopUp) ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () async {
                      Map<String, dynamic> state;
                      try {
                        state = await context
                            .read<CustomerDepositProvider>()
                            .adjustmentState(customer.id, entry.referenceId);
                      } catch (_) {
                        if (!context.mounted) return;
                        CustomToast.show(
                          context,
                          message:
                              'Status koreksi belum dapat diperiksa. Coba lagi.',
                          isError: true,
                        );
                        return;
                      }
                      if (!context.mounted) return;
                      await CustomerDepositReceiptShare.send(
                        context: context,
                        customerName: customer.name,
                        customerPhone: customer.phone,
                        title: 'TOP UP DEPOSIT',
                        amount: _signedAmount(balanceDelta),
                        depositType: entry.depositType == 'KG'
                            ? 'Deposit Kg'
                            : 'Deposit Rupiah',
                        createdAt: entry.createdAt == null
                            ? '-'
                            : DateFormat(
                                'dd MMM yyyy, HH:mm',
                                'id_ID',
                              ).format(entry.createdAt!.toLocal()),
                        balanceAfter: _amount(entry.balanceAfter),
                        cashAmount: _cash(entry.paidAmount),
                        paymentMethod: entry.paymentMethod,
                        createdBy: entry.createdByName.trim().isEmpty
                            ? 'Sistem'
                            : entry.createdByName,
                        note: entry.note,
                        adjustmentNote: _shareAdjustmentSummary(state),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    child: const Text(
                      'KIRIM KE WHATSAPP',
                      style: TextStyle(fontSize: 14, fontWeight: AppFont.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppPalette.ink,
                    side: const BorderSide(color: Color(0xFFD9E2EA)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  child: const Text(
                    'Kembali',
                    style: TextStyle(fontSize: 14, fontWeight: AppFont.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double get _balanceDelta {
    if (entry.entryType == 'TOP_UP') return entry.amount.abs();
    if (entry.entryType == 'CORRECTION') return entry.amount;
    if (entry.entryType == 'USAGE_REVERSAL') return entry.amount.abs();
    return -entry.amount.abs();
  }

  String _signedAmount(double value) => value > 0
      ? '+${_amount(value)}'
      : value < 0
      ? '-${_amount(value.abs())}'
      : _amount(0);

  String _signedCash(double value) => value > 0
      ? '+${_cash(value)}'
      : value < 0
      ? '-${_cash(value.abs())}'
      : _cash(0);

  Widget _buildTransactionHero(String title, double balanceDelta) {
    final isTopUp = entry.entryType == 'TOP_UP';
    final isRefund = entry.entryType == 'REFUND';
    final isUsageReversal = entry.entryType == 'USAGE_REVERSAL';
    final icon = entry.entryType == 'CORRECTION'
        ? Icons.edit_note_rounded
        : isTopUp
        ? Icons.account_balance_wallet_outlined
        : isRefund
        ? Icons.settings_backup_restore_rounded
        : isUsageReversal
        ? Icons.undo_rounded
        : Icons.shopping_bag_outlined;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppPalette.primary, AppPalette.primaryWarm],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppPalette.primaryWarm.withValues(alpha: .35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .22)),
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 10),
          Text(
            title.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: AppFont.w600,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            balanceDelta > 0
                ? 'Saldo deposit bertambah'
                : balanceDelta < 0
                ? 'Saldo deposit berkurang'
                : 'Saldo deposit tidak berubah',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
          const SizedBox(height: 7),
          Text(
            _signedAmount(balanceDelta),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: AppFont.w700,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashCard(double cashDelta) {
    final isTopUp = entry.entryType == 'TOP_UP';
    final isUsage = entry.entryType == 'USAGE';
    final cashTitle = cashDelta > 0
        ? 'Uang diterima'
        : cashDelta < 0
        ? 'Uang dikembalikan'
        : 'Tidak ada perpindahan uang';
    final cashColor = cashDelta > 0
        ? AppPalette.success
        : cashDelta < 0
        ? AppPalette.danger
        : AppPalette.muted;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppDecorations.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'UANG PADA TRANSAKSI INI',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppPalette.muted,
              fontSize: 11,
              fontWeight: AppFont.w700,
              letterSpacing: .5,
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cashColor.withValues(alpha: .1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  cashDelta > 0
                      ? Icons.south_west_rounded
                      : cashDelta < 0
                      ? Icons.north_east_rounded
                      : Icons.remove_circle_outline_rounded,
                  color: cashColor,
                  size: 23,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                cashTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 14,
                  fontWeight: AppFont.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _signedCash(cashDelta),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cashColor,
                  fontSize: 22,
                  fontWeight: AppFont.w700,
                  height: 1.1,
                ),
              ),
            ],
          ),
          if (cashDelta != 0 && entry.paymentMethod.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _line('Metode pembayaran', entry.paymentMethod.trim()),
          ],
          if (isUsage) ...[
            const SizedBox(height: 8),
            const Text(
              'Pemakaian ini menggunakan saldo deposit. Pembayaran lain, bila ada, tercatat di pesanan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppPalette.muted,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ] else if (cashDelta == 0) ...[
            const SizedBox(height: 8),
            const Text(
              'Mutasi saldo ini tidak disertai uang masuk atau keluar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppPalette.muted,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
          if (isTopUp && entry.discountAmount > 0) ...[
            const Divider(height: 20),
            _line('Diskon program deposit', _cash(entry.discountAmount)),
          ],
        ],
      ),
    );
  }

  Widget _adjustmentLoadError() => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Riwayat penyesuaian belum dapat dimuat',
            style: TextStyle(color: AppPalette.ink, fontWeight: AppFont.w700),
          ),
          const SizedBox(height: 5),
          const Text(
            'Rincian top up awal tetap dapat dilihat di atas.',
            style: TextStyle(color: AppPalette.muted, fontSize: 12),
          ),
          TextButton(
            onPressed: () => setState(() {
              _adjustmentState = context
                  .read<CustomerDepositProvider>()
                  .adjustmentState(customer.id, entry.referenceId);
            }),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );

  Widget _buildTopUpTimeline(Map<String, dynamic> state) {
    final currentValue = (state['current_value'] as num?)?.toDouble();
    final currentPaid = (state['current_paid'] as num?)?.toDouble();
    final eventMaps = (state['events'] as List?) ?? const [];
    final events = eventMaps
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final adjustmentCount =
        (state['adjustment_count'] as num?)?.toInt() ?? events.length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (adjustmentCount > 0 &&
              currentValue != null &&
              currentPaid != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppPalette.primaryBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOP UP INI SUDAH DISESUAIKAN',
                    style: TextStyle(
                      color: AppPalette.primaryDeep,
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _line(
                    'Nilai top up setelah penyesuaian',
                    _amount(currentValue),
                  ),
                  _line('Total uang bersih rangkaian ini', _cash(currentPaid)),
                  const SizedBox(height: 6),
                  const Text(
                    'Angka di atas adalah hasil top up awal beserta koreksi/refund terkait, bukan saldo dompet pelanggan saat ini.',
                    style: TextStyle(
                      color: AppPalette.muted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            decoration: AppDecorations.card(radius: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'RIWAYAT TOP UP INI',
                  style: TextStyle(
                    color: AppPalette.ink,
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                    letterSpacing: .4,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Perubahan deposit dan uang aktual dicatat terpisah pada tiap peristiwa.',
                  style: TextStyle(
                    color: AppPalette.muted,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                _timelineEvent(
                  title: 'Top up awal',
                  date: entry.createdAt,
                  actor: entry.createdByName,
                  balanceDelta: entry.amount.abs(),
                  cashDelta: entry.paidAmount,
                  method: entry.paymentMethod,
                  note: entry.note,
                ),
                for (final event in events) ...[
                  const Divider(height: 16),
                  _timelineEvent(
                    title: event['kind'] == 'REFUND' ? 'Refund' : 'Koreksi',
                    date: DateTime.tryParse('${event['created_at'] ?? ''}'),
                    actor: '${event['created_by_name'] ?? ''}',
                    balanceDelta:
                        (event['value_delta'] as num?)?.toDouble() ?? 0,
                    cashDelta: (event['cash_delta'] as num?)?.toDouble() ?? 0,
                    method: '${event['payment_method'] ?? ''}',
                    note: '${event['note'] ?? ''}',
                  ),
                ],
                if (adjustmentCount > 0 && events.isEmpty) ...[
                  const Divider(height: 16),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Rincian penyesuaian belum tersedia. Lihat riwayat deposit pelanggan.',
                      style: TextStyle(color: AppPalette.muted, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineEvent({
    required String title,
    required DateTime? date,
    required String actor,
    required double balanceDelta,
    required double cashDelta,
    required String method,
    required String note,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 14,
            fontWeight: AppFont.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _dateText(date),
          style: const TextStyle(color: AppPalette.muted, fontSize: 11),
        ),
        if (actor.trim().isNotEmpty)
          Text(
            'Oleh ${actor.trim()}',
            style: const TextStyle(color: AppPalette.muted, fontSize: 11),
          ),
        const SizedBox(height: 8),
        _line(
          _depositMovementLabel(balanceDelta),
          _signedAmount(balanceDelta),
          valueColor: balanceDelta > 0
              ? AppPalette.success
              : balanceDelta < 0
              ? AppPalette.danger
              : AppPalette.muted,
        ),
        _line(
          _cashMovementLabel(cashDelta),
          _signedCash(cashDelta),
          valueColor: cashDelta > 0
              ? AppPalette.success
              : cashDelta < 0
              ? AppPalette.danger
              : AppPalette.muted,
        ),
        if (cashDelta != 0 && method.trim().isNotEmpty)
          _line('Metode pembayaran', method.trim()),
        if (note.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              'Catatan: ${note.trim()}',
              style: const TextStyle(
                color: AppPalette.muted,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
      ],
    ),
  );

  String _dateText(DateTime? value) => value == null
      ? '-'
      : DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(value.toLocal());

  String _depositMovementLabel(double value) {
    if (value > 0) return 'Deposit ditambahkan';
    if (value < 0) return 'Deposit dikurangi';
    return 'Deposit tidak berubah';
  }

  String _cashMovementLabel(double value) {
    if (value > 0) return 'Uang diterima';
    if (value < 0) return 'Uang dikembalikan';
    return 'Tidak ada perpindahan uang';
  }

  String _shareAdjustmentSummary(Map<String, dynamic> state) {
    final count = (state['adjustment_count'] as num?)?.toInt() ?? 0;
    if (count == 0) return '';
    final currentValue = (state['current_value'] as num?)?.toDouble();
    final currentPaid = (state['current_paid'] as num?)?.toDouble();
    final lines = <String>[
      'Bukti ini mencatat top up awal, sebelum penyesuaian berikutnya.',
      if (currentValue != null)
        'Nilai top up setelah penyesuaian: ${_amount(currentValue)}',
      if (currentPaid != null)
        'Total uang bersih rangkaian top up ini: ${_cash(currentPaid)}',
    ];
    final events = (state['events'] as List?) ?? const [];
    for (final raw in events.whereType<Map>()) {
      final event = Map<String, dynamic>.from(raw);
      final balance = (event['value_delta'] as num?)?.toDouble() ?? 0;
      final cash = (event['cash_delta'] as num?)?.toDouble() ?? 0;
      final label = event['kind'] == 'REFUND' ? 'Refund' : 'Koreksi';
      final method = '${event['payment_method'] ?? ''}'.trim();
      lines.add(
        '$label (${_dateText(DateTime.tryParse('${event['created_at'] ?? ''}'))}): saldo ${_signedAmount(balance)}, kas ${_signedCash(cash)}${cash != 0 && method.isNotEmpty ? ' via $method' : ''}',
      );
    }
    return lines.join('\n');
  }

  Widget _buildTransactionSummary(BuildContext context, Color color) {
    final actor = entry.createdByName.trim().isEmpty
        ? 'Sistem'
        : entry.createdByName;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: AppDecorations.card(radius: 18),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'RINCIAN TRANSAKSI',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: AppFont.w700,
                letterSpacing: .4,
              ),
            ),
          ),
          const SizedBox(height: 6),
          _line('Pelanggan', customer.name),
          _line('Dibuat oleh', actor),
          _line(
            'Jenis saldo',
            entry.depositType == 'KG' ? 'Deposit Kg' : 'Deposit Rupiah',
          ),
          _line(
            'Waktu',
            entry.createdAt == null
                ? '-'
                : DateFormat(
                    'dd MMM yyyy, HH:mm',
                    'id_ID',
                  ).format(entry.createdAt!.toLocal()),
          ),
          const Divider(height: 18),
          _line('Saldo sebelum', _amount(entry.balanceBefore)),
          _line(
            'Saldo sesudah',
            _amount(entry.balanceAfter),
            valueColor: AppPalette.primaryDeep,
            emphasize: true,
          ),
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Saldo ini adalah kondisi pada waktu transaksi, bukan saldo pelanggan saat ini.',
                style: TextStyle(
                  color: AppPalette.muted,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          ),
          if (entry.note.trim().isNotEmpty) _noteBlock(entry.note.trim()),
          if (entry.entryType == 'USAGE' &&
              entry.referenceId.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            _relatedOrderButton(context),
          ],
        ],
      ),
    );
  }

  Widget _relatedOrderButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  DetailPesananScreen(transactionId: entry.referenceId),
            ),
          ),
          icon: const Icon(Icons.receipt_long_outlined, size: 18),
          label: const Text('Lihat Pesanan Terkait'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppPalette.primary,
            side: const BorderSide(color: AppPalette.primary),
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(fontSize: 13, fontWeight: AppFont.w700),
          ),
        ),
      ),
    );
  }

  Widget _noteBlock(String note) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 8, bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF8F9FA),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFFE8EDF0)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Catatan',
          style: TextStyle(
            color: Color(0xFF806F6C),
            fontSize: 14,
            fontWeight: AppFont.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          note,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 14,
            fontWeight: AppFont.w600,
            height: 1.35,
          ),
        ),
      ],
    ),
  );

  Widget _line(
    String label,
    String value, {
    Color valueColor = AppPalette.ink,
    bool emphasize = false,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 16.5;
      final stack = largeText || constraints.maxWidth < 300;
      const labelStyle = TextStyle(
        color: Color(0xFF806F6C),
        fontSize: 14,
        fontWeight: AppFont.w500,
        height: 1.3,
      );
      final valueStyle = TextStyle(
        color: valueColor,
        fontSize: emphasize ? 16 : 14,
        fontWeight: emphasize ? AppFont.w700 : AppFont.w600,
        height: 1.3,
      );
      if (stack) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: labelStyle),
              const SizedBox(height: 4),
              Text(value, style: valueStyle),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: Text(label, style: labelStyle)),
            const SizedBox(width: 16),
            Expanded(
              flex: 6,
              child: Text(value, textAlign: TextAlign.right, style: valueStyle),
            ),
          ],
        ),
      );
    },
  );

  String _amount(double value) => entry.depositType.toUpperCase() == 'KG'
      ? '${formatCompactQuantity(value)} Kg'
      : NumberFormat.currency(
          locale: 'id_ID',
          symbol: 'Rp',
          decimalDigits: 0,
        ).format(value);

  String _cash(double value) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  ).format(value);
}
