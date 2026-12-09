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
import 'package:piposmart_pro/screens/report/deposit/widgets/deposit_customer_picker.dart';

class DepositFilterSheet extends StatelessWidget {
  final String activity;
  final String depositType;
  final Customer? selectedCustomer;
  final List<Customer> customers;
  const DepositFilterSheet({
    super.key,
    required this.activity,
    required this.depositType,
    required this.selectedCustomer,
    required this.customers,
  });

  @override
  Widget build(BuildContext context) {
    String selectedActivity = activity;
    String selectedType = depositType;
    Customer? customer = selectedCustomer;
    return StatefulBuilder(
      builder: (context, setState) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter Laporan Deposit',
                style: TextStyle(fontSize: 18, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 18),
              if (customers.isNotEmpty) ...[
                const Text(
                  'Pelanggan',
                  style: TextStyle(fontWeight: AppFont.w600),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked =
                        await showModalBottomSheet<DepositCustomerSelection>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => DepositCustomerPicker(
                            customers: customers,
                            selectedCustomer: customer,
                          ),
                        );
                    if (picked != null) {
                      setState(() => customer = picked.customer);
                    }
                  },
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text(
                    customer?.name ?? 'Semua pelanggan',
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    foregroundColor: AppPalette.ink,
                    side: const BorderSide(color: Color(0xFFE4E9EE)),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (customer != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => customer = null),
                      child: const Text('Hapus pilihan'),
                    ),
                  ),
                const SizedBox(height: 6),
              ],
              const Text(
                'Aktivitas',
                style: TextStyle(fontWeight: AppFont.w600),
              ),
              Wrap(
                spacing: 8,
                children:
                    [
                          ('Semua', ''),
                          ('Top Up', 'TOP_UP'),
                          ('Koreksi', 'CORRECTION'),
                          ('Pemakaian', 'USAGE'),
                          ('Pengembalian', 'REFUND'),
                        ]
                        .map(
                          (item) => ChoiceChip(
                            label: Text(item.$1),
                            selected: selectedActivity == item.$2,
                            onSelected: (_) =>
                                setState(() => selectedActivity = item.$2),
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Jenis saldo',
                style: TextStyle(fontWeight: AppFont.w600),
              ),
              Wrap(
                spacing: 8,
                children: [('Semua', ''), ('Rupiah', 'RUPIAH'), ('Kg', 'KG')]
                    .map(
                      (item) => ChoiceChip(
                        label: Text(item.$1),
                        selected: selectedType == item.$2,
                        onSelected: (_) =>
                            setState(() => selectedType = item.$2),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    DepositFilterResult(
                      activity: selectedActivity,
                      depositType: selectedType,
                      customer: customer,
                    ),
                  ),
                  child: const Text('Terapkan Filter'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DepositFilterResult {
  final String activity;
  final String depositType;
  final Customer? customer;

  const DepositFilterResult({
    required this.activity,
    required this.depositType,
    required this.customer,
  });
}
