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

class DepositReportSkeleton extends StatelessWidget {
  const DepositReportSkeleton();

  @override
  Widget build(BuildContext context) => const AppShimmer(
    child: Column(
      children: [
        AppSkeletonBox(height: 150, radius: 20),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: AppSkeletonBox(height: 84, radius: 16)),
            SizedBox(width: 12),
            Expanded(child: AppSkeletonBox(height: 84, radius: 16)),
          ],
        ),
        SizedBox(height: 16),
        AppSkeletonBox(height: 260, radius: 16),
      ],
    ),
  );
}
