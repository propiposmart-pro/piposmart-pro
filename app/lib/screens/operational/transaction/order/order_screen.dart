import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/widgets/foto_sebelum_section.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/antar_jemput.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/modal_parfum_selection.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/optional_item_note_widget.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/rak_selector.dart';
import 'package:piposmart_pro/screens/settings/parfum/widgets/modal_add_parfum.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/service_usage_tracker.dart';
import '../../../../data/models/customer_model.dart';
import '../../../../data/models/service_model.dart';
import '../../../../data/models/transaction_model.dart';
import '../../../../data/models/parfum_model.dart';
import '../../../../providers/auth_provider.dart';
import '../../../../providers/parfum_provider.dart';
import '../../../../providers/service_provider.dart';
import '../../../../providers/transaction_provider.dart';
import 'customer_selection_screen.dart';
import 'service_selection_screen.dart';

import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/responsive_center.dart';
import 'package:piposmart_pro/shared/widgets/ticket_shell.dart';

part 'widgets/order_screen_widgets.dart';

class OrderScreen extends StatefulWidget {
  final String? editTransactionId;

  const OrderScreen({super.key, this.editTransactionId});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const double _maxQty = 999999.9999;
  static const int _maxIntegerDigits = 6;
  static const int _maxDecimalDigits = 4;

  final _currencyFormatter = NumberFormat.currency(
    locale: 'id',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  Map<String, int> _usageCounts = {};
  List<String> _recentServiceIds = [];
  bool _isRepeating = false;
  int _step = 0;
  final _scroll = ScrollController();
  static const _stepLabels = ['Pelanggan', 'Detail', 'Konfirmasi'];

  bool get _isEditMode => widget.editTransactionId != null;
  // Karyawan default hanya boleh mengubah item, parfum, catatan, dan rak
  // pada pesanan yang sudah ada; layanan dan jumlah dikunci.
  bool get _canEditDetail =>
      !_isEditMode || context.read<AuthProvider>().canUpdateTransactionDetail;
  bool get _isPaidEditMode =>
      _isEditMode &&
      context.read<TransactionProvider>().currentDetail?.paymentStatus ==
          'Lunas';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeScreen();
    });
  }

  Future<void> _initializeScreen() async {
    final trxProvider = context.read<TransactionProvider>();
    final parfumProvider = context.read<ParfumProvider>();
    final serviceProvider = context.read<ServiceProvider>();

    await parfumProvider.fetchParfums();
    if (!mounted) return;

    // Untuk fitur "Tambah Cepat": pastikan daftar layanan tersedia & muat
    // riwayat pemakaian lokal untuk pengurutan chip.
    if (serviceProvider.categories.isEmpty) {
      await serviceProvider.fetchServices();
    }
    // Ranking global se-outlet (dari backend) untuk urutan chip "Tambah Cepat".
    serviceProvider.fetchPopularServices();
    final counts = await ServiceUsageTracker.getCounts();
    final recentIds = await ServiceUsageTracker.getRecentIds();
    if (!mounted) return;
    setState(() {
      _usageCounts = counts;
      _recentServiceIds = recentIds;
    });

    if (_isEditMode) {
      if (trxProvider.currentDetail == null ||
          trxProvider.currentDetail!.id != widget.editTransactionId) {
        await trxProvider.fetchTransactionById(widget.editTransactionId!);
        if (!mounted) return;
      }

      final detail = trxProvider.currentDetail;
      if (detail != null) {
        trxProvider.loadCartFromEdit(detail);
        trxProvider.syncSelectedParfumFromList(parfumProvider.parfums);
        if (detail.customer != null) trxProvider.setCustomer(detail.customer!);
        trxProvider.setNotes(detail.notes);
      }
    } else {
      if (!trxProvider.isOrderActive) {
        trxProvider.startNewOrder();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trxProvider = context.watch<TransactionProvider>();
    final parfumProvider = context.watch<ParfumProvider>();
    final authProvider = context.watch<AuthProvider>();
    final customer = trxProvider.selectedCustomer;

    // Tombol back HP mengikuti tombol panah di app bar: di langkah 2/3 kembali
    // ke langkah sebelumnya dengan data pesanan tetap utuh, bukan keluar ke Beranda.
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_step > 0) _goToStep(_step - 1);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: _buildAppBar(trxProvider),
        body: Column(
          children: [
            Expanded(
              child: ResponsiveCenter(
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: _isEditMode
                      ? _buildEditContent(
                          trxProvider,
                          parfumProvider,
                          authProvider,
                          customer,
                        )
                      : _buildStepContent(
                          trxProvider,
                          parfumProvider,
                          customer,
                        ),
                ),
              ),
            ),
            ResponsiveCenter(child: _buildBottomAction(trxProvider)),
          ],
        ),
      ),
    );
  }

  /// Mode edit: tampilan satu halaman seperti sebelumnya.
  Widget _buildEditContent(
    TransactionProvider trxProvider,
    ParfumProvider parfumProvider,
    AuthProvider authProvider,
    Customer? customer,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        _buildCustomerSection(customer),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailOrderCard(trxProvider, customer),
              const SizedBox(height: 20),
              const OptionalItemsNotesWidget(showNotes: false),
              const SizedBox(height: 28),
              _buildParfumSection(parfumProvider, trxProvider),
              const SizedBox(height: 28),
              const RakSelector(),
              const SizedBox(height: 28),
              const OptionalItemsNotesWidget(showItems: false),
              const SizedBox(height: 20),
              JemputAntarWidget(
                initialData: trxProvider.jemputAntar,
                lockDeliveryFee:
                    _isPaidEditMode || !authProvider.canUpdateDeliveryFee,
                onUnauthorizedFeeEdit: () {
                  CustomToast.show(
                    context,
                    message:
                        'Anda tidak memiliki izin untuk mengubah biaya antar/jemput.',
                    isError: true,
                  );
                },
                onChanged: (data) {
                  context.read<TransactionProvider>().setJemputAntar(data);
                },
              ),
              const SizedBox(height: 20),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ],
    );
  }

  /// Mode pesanan baru: tiga langkah (Pelanggan, Detail, Konfirmasi).
  Widget _buildStepContent(
    TransactionProvider trxProvider,
    ParfumProvider parfumProvider,
    Customer? customer,
  ) {
    final Widget content;
    switch (_step) {
      case 0:
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCustomerSection(customer),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (customer != null) _buildQuickAddSection(trxProvider),
                  _buildDetailOrderCard(trxProvider, customer),
                ],
              ),
            ),
          ],
        );
        break;
      case 1:
        content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OptionalItemsNotesWidget(showNotes: false),
              const SizedBox(height: 28),
              _buildParfumSection(parfumProvider, trxProvider),
              const SizedBox(height: 28),
              const RakSelector(),
              const SizedBox(height: 28),
              const OptionalItemsNotesWidget(showItems: false),
              if (context.watch<AppProvider>().outlet?.isFotoCucian == 1) ...[
                const SizedBox(height: 28),
                const FotoSebelumSection(),
              ],
            ],
          ),
        );
        break;
      default:
        content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _buildConfirmationCard(trxProvider, parfumProvider, customer),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _buildStepIndicator(),
        ),
        const SizedBox(height: 28),
        content,
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildStepIndicator() {
    const inactive = Color(0xFFE3E7EE);
    const lastIndex = 2;

    Widget line({required bool filled}) {
      return Expanded(
        child: SizedBox(
          height: 30,
          child: CustomPaint(
            painter: _ZigzagPainter(
              color: filled ? AppPalette.primary : inactive,
            ),
          ),
        ),
      );
    }

    Widget column(int i) {
      final done = i < _step;
      final active = i == _step;
      final reached = i <= _step;
      return Expanded(
        child: GestureDetector(
          onTap: i < _step ? () => _goToStep(i) : null,
          behavior: HitTestBehavior.opaque,
          child: Column(
            children: [
              SizedBox(
                height: 30,
                child: Row(
                  children: [
                    i == 0
                        ? const Expanded(child: SizedBox.shrink())
                        : line(filled: i <= _step),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: reached ? AppPalette.primary : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: reached ? AppPalette.primary : inactive,
                          width: 2,
                        ),
                      ),
                      child: done
                          ? const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: Colors.white,
                            )
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: AppFont.w800,
                                color: active ? Colors.white : AppPalette.muted,
                              ),
                            ),
                    ),
                    i == lastIndex
                        ? const Expanded(child: SizedBox.shrink())
                        : line(filled: i < _step),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _stepLabels[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? AppFont.w800 : AppFont.w600,
                  color: reached ? AppPalette.ink : AppPalette.muted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [column(0), column(1), column(2)],
      ),
    );
  }

  Widget _buildConfirmationCard(
    TransactionProvider trxProvider,
    ParfumProvider parfumProvider,
    Customer? customer,
  ) {
    final parfum = trxProvider.selectedParfum;
    final notes = trxProvider.notes.trim();
    final items = trxProvider.cartItems;

    Widget infoTile({
      required IconData icon,
      required String label,
      required String value,
    }) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1B2A41).withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppPalette.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 20, color: AppPalette.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: AppFont.w700,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer?.name ?? '-',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w900,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      customer == null ? '' : '#${customer.kode}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            infoTile(
              icon: Icons.local_laundry_service_outlined,
              label: 'Layanan',
              value: '${items.length} layanan',
            ),
            infoTile(
              icon: Icons.spa_outlined,
              label: 'Parfum',
              value: parfum?.nama ?? 'Tanpa parfum',
            ),
            infoTile(
              icon: Icons.inventory_2_outlined,
              label: 'Rak',
              value: trxProvider.selectedRakId == null
                  ? 'Tanpa rak'
                  : 'Terpilih',
            ),
            infoTile(
              icon: Icons.sticky_note_2_outlined,
              label: 'Keterangan',
              value: notes.isEmpty ? '-' : notes,
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'RINCIAN LAYANAN',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 0.8,
            fontWeight: AppFont.w800,
            color: AppPalette.muted,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD9DEE7)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFEEF0F4)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F6F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: _buildItemImage(items[i].iconPath),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].serviceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w800,
                                color: AppPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${TransactionProvider.formatServiceQty(items[i].qty)} ${TransactionProvider.displayUnit(items[i].unit)} × ${_currencyFormatter.format(items[i].price)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _currencyFormatter.format(items[i].subtotal),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w900,
                          color: AppPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _goToStep(int index) {
    setState(() => _step = index);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _goNext(TransactionProvider provider) {
    if (_step == 0) {
      if (provider.selectedCustomer == null) {
        CustomToast.show(
          context,
          message: 'Pilih pelanggan dulu',
          isError: true,
        );
        return;
      }
      if (provider.cartItems.isEmpty) {
        CustomToast.show(
          context,
          message: 'Tambahkan minimal satu layanan',
          isError: true,
        );
        return;
      }
    }
    _goToStep(_step + 1);
  }

  AppBar _buildAppBar(TransactionProvider provider) {
    return AppBar(
      title: Text(
        _isEditMode ? 'Edit Pesanan' : 'Buat Pesanan',
        style: const TextStyle(
          color: Colors.black,
          fontSize: 16,
          fontWeight: AppFont.w800,
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
        onPressed: () {
          if (_step > 0) {
            _goToStep(_step - 1);
            return;
          }
          provider.endOrder();
          Navigator.pop(context);
        },
      ),
      backgroundColor: Colors.white,
      elevation: 0,
    );
  }
}

/// Garis penyambung bergaya petir (zig-zag) di tengah tinggi lingkaran.
class _ZigzagPainter extends CustomPainter {
  final Color color;

  const _ZigzagPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final mid = size.height / 2;
    const amp = 5.0;
    final path = Path()..moveTo(0, mid);
    const steps = 3;
    for (var i = 1; i <= steps; i++) {
      final x = size.width * i / steps;
      final y = i.isOdd ? mid - amp : mid + amp;
      if (i == steps) {
        path.lineTo(size.width, mid);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ZigzagPainter old) => old.color != color;
}
