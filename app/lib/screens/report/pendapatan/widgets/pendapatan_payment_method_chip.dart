import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/data/models/income_detail_model.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:piposmart_pro/screens/operational/customer/customer_deposit_history_screen.dart';
import 'package:piposmart_pro/data/models/customer_deposit_model.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/providers/customer_deposit_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

class PendapatanPaymentMethodChip extends StatelessWidget {
  final String label;
  final String assetPath;

  const PendapatanPaymentMethodChip({
    required this.label,
    required this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 150),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFECEFF2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            assetPath,
            width: 12,
            height: 12,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.payment_rounded,
              size: 11,
              color: Color(0xFF9AA1AA),
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: AppFont.w800,
                color: Color(0xFF6D747D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
