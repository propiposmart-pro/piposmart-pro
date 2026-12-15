import 'package:piposmart_pro/core/theme/app_font.dart';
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
  bool _isRepeating = false;

  bool get _isEditMode => widget.editTransactionId != null;
  bool get _isPaidEditMode =>
      _isEditMode &&
      context.read<TransactionProvider>().currentDetail?.paymentStatus ==
          'Lunas';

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
    if (!mounted) return;
    setState(() => _usageCounts = counts);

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

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(trxProvider),
      body: Column(
        children: [
          Expanded(
            child: ResponsiveCenter(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    _buildCustomerSection(customer),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!_isEditMode && customer != null) ...[
                            _buildQuickAddSection(trxProvider),
                          ],
                          _buildDetailOrderCard(trxProvider, customer),
                          const SizedBox(height: 20),
                          const OptionalItemsNotesWidget(showNotes: false),
                          const SizedBox(height: 20),
                          _buildParfumSection(parfumProvider, trxProvider),
                          const SizedBox(height: 20),
                          const RakSelector(),
                          const SizedBox(height: 20),
                          const OptionalItemsNotesWidget(showItems: false),
                          const SizedBox(height: 20),
                          if (_isEditMode) ...[
                            JemputAntarWidget(
                              initialData: trxProvider.jemputAntar,
                              lockDeliveryFee:
                                  _isPaidEditMode ||
                                  !authProvider.canUpdateDeliveryFee,
                              onUnauthorizedFeeEdit: () {
                                CustomToast.show(
                                  context,
                                  message:
                                      'Anda tidak memiliki izin untuk mengubah biaya antar/jemput.',
                                  isError: true,
                                );
                              },
                              onChanged: (data) {
                                context
                                    .read<TransactionProvider>()
                                    .setJemputAntar(data);
                              },
                            ),
                            const SizedBox(height: 20),
                          ],
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ResponsiveCenter(child: _buildBottomAction(trxProvider)),
        ],
      ),
    );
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
        icon: const Icon(Icons.arrow_back, color: Colors.black, size: 20),
        onPressed: () {
          provider.endOrder();
          Navigator.pop(context);
        },
      ),
      backgroundColor: Colors.white,
      elevation: 0,
    );
  }
}
