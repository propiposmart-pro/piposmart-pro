import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/customer_deposit_model.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/deposit_report_model.dart';
import 'package:piposmart_pro/providers/deposit_report_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/operational/customer/customer_deposit_history_screen.dart';
import '../deposit_activity_history_screen.dart';
import '../deposit_analytics_screen.dart';

class DepositCustomerPicker extends StatefulWidget {
  final List<Customer> customers;
  final Customer? selectedCustomer;

  const DepositCustomerPicker({
    super.key,
    required this.customers,
    required this.selectedCustomer,
  });

  @override
  State<DepositCustomerPicker> createState() => _DepositCustomerPickerState();
}

class _DepositCustomerPickerState extends State<DepositCustomerPicker> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final customers = widget.customers.where((customer) {
      return query.isEmpty ||
          customer.name.toLowerCase().contains(query) ||
          customer.phone.toLowerCase().contains(query) ||
          customer.kode.toLowerCase().contains(query);
    }).toList();
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      height: MediaQuery.sizeOf(context).height * .72,
      padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFD7DEE5),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 16),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pilih Pelanggan',
              style: TextStyle(fontSize: 18, fontWeight: AppFont.w700),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Cari pelanggan atau nomor WA',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: const Color(0xFFF7F9FB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE4E9EE)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: customers.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppPalette.primaryPale,
                      child: Icon(
                        Icons.people_outline_rounded,
                        color: AppPalette.primary,
                      ),
                    ),
                    title: const Text('Semua pelanggan'),
                    trailing: widget.selectedCustomer == null
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppPalette.primary,
                          )
                        : null,
                    onTap: () => Navigator.pop(
                      context,
                      const DepositCustomerSelection(customer: null),
                    ),
                  );
                }
                final customer = customers[index - 1];
                final isSelected = customer.id == widget.selectedCustomer?.id;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFFFE5DD),
                    backgroundImage: AssetImage(
                      customerAvatarAsset(customer.gender),
                    ),
                  ),
                  title: Text(
                    customer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    customer.phone.trim().isEmpty
                        ? 'No. WA belum diisi'
                        : customer.phone,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppPalette.primary,
                        )
                      : null,
                  onTap: () => Navigator.pop(
                    context,
                    DepositCustomerSelection(customer: customer),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DepositCustomerSelection {
  final Customer? customer;

  const DepositCustomerSelection({required this.customer});
}
