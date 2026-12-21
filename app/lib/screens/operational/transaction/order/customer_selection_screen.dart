import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:provider/provider.dart';
import '../../../../providers/customer_provider.dart';
import '../../../../providers/transaction_provider.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../report/widgets/report_error_view.dart';
import '../../../../data/models/customer_model.dart';
import '../../customer/manage_customer_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class CustomerSelectionScreen extends StatefulWidget {
  const CustomerSelectionScreen({super.key});

  @override
  State<CustomerSelectionScreen> createState() =>
      _CustomerSelectionScreenState();
}

class _CustomerSelectionScreenState extends State<CustomerSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().fetchCustomers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final trxProvider = context.read<TransactionProvider>();
    final query = _searchQuery.trim().toLowerCase();
    final queryDigits = query.replaceAll(RegExp(r'\D'), '');
    final filteredCustomers = customerProvider.customers.where((c) {
      final name = c.name.toLowerCase();
      final code = c.kode.toLowerCase();
      final phone = c.phone.toLowerCase();
      final formattedPhone = c.formattedPhone.toLowerCase();
      final phoneDigits = c.phone.replaceAll(RegExp(r'\D'), '');
      return name.contains(query) ||
          code.contains(query) ||
          phone.contains(query) ||
          formattedPhone.contains(query) ||
          (queryDigits.isNotEmpty && phoneDigits.contains(queryDigits));
    }).toList();

    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        title: const Text(
          'Pilih Customer',
          style: TextStyle(color: Colors.black, fontSize: 16),
        ),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Bar Pencarian
          Padding(
            padding: const EdgeInsets.all(20),
            child: AppSearchField(
              controller: _searchController,
              hintText: "Cari nama, No. WA, atau kode",
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),

          if (_searchQuery.trim().isEmpty)
            Expanded(
              child: customerProvider.isLoading && !customerProvider.hasLoaded
                  ? const CustomerListSkeleton()
                  : customerProvider.errorMessage != null &&
                        !customerProvider.hasLoaded
                  ? ReportErrorView(
                      message: customerProvider.errorMessage!,
                      onRetry: customerProvider.fetchCustomers,
                      color: AppPalette.primary,
                    )
                  : filteredCustomers.isEmpty
                  ? const EmptyStateWidget(
                      imagePath: MascotAssets.emptyPelanggan,
                      imageWidth: 200,
                      message: "Customer tidak ditemukan",
                    )
                  : Column(
                      children: [
                        if (customerProvider.isLoading)
                          const LinearProgressIndicator(
                            minHeight: 2,
                            color: AppPalette.primary,
                            backgroundColor: AppPalette.primaryPale,
                          ),
                        Expanded(
                          child: RefreshIndicator(
                            color: AppPalette.primary,
                            onRefresh: customerProvider.fetchCustomers,
                            child: ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                              itemCount: filteredCustomers.length,
                              itemBuilder: (context, index) {
                                final customer = filteredCustomers[index];
                                return _buildCustomerCard(
                                  customer,
                                  trxProvider,
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
      // Tombol Tambah Customer Baru
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Center(
            heightFactor: 1,
            child: FractionallySizedBox(
              widthFactor: 0.7,
              child: ElevatedButton(
                onPressed: () => _goToAddCustomer(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: const Text(
                  "TAMBAH CUSTOMER",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomerCard(
    Customer customer,
    TransactionProvider trxProvider,
  ) {
    final hasPhone = customer.phone.trim().isNotEmpty;
    final deposit = customer.depositRupiah;
    final fmt = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    void pick() {
      trxProvider.setCustomer(customer);
      Navigator.pop(context);
    }

    final meta = [
      if (customer.kode.isNotEmpty) '#${customer.kode}',
      hasPhone ? customer.formattedPhone : 'No. WA kosong',
    ].join('  ·  ');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE9ECF1)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F2A44).withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipOval(
                  child: Image.asset(
                    customerAvatarAsset(customer.gender),
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: AppFont.w800,
                          fontSize: 16,
                          color: AppPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FA),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Saldo deposit',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          customer.hasDeposit
                              ? customer.depositSummary
                              : fmt.format(deposit),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w800,
                            color: deposit > 0
                                ? AppPalette.primary
                                : AppPalette.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 42,
                    child: ElevatedButton(
                      onPressed: pick,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppPalette.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Pilih',
                        style: TextStyle(
                          fontWeight: AppFont.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _goToAddCustomer() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ManageCustomerScreen()),
    );

    if (result != null && result is Customer && mounted) {
      context.read<TransactionProvider>().setCustomer(result);
      Navigator.pop(context);
    }
  }
}
