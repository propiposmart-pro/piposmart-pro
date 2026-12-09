import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

class LoyaltyReportSkeleton extends StatelessWidget {
  const LoyaltyReportSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const AppShimmer(
    child: SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(18, 14, 18, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSkeletonBox(width: 170, height: 20, radius: 8),
          SizedBox(height: 12),
          AppSkeletonBox(height: 142, radius: 24),
          SizedBox(height: 14),
          AppSkeletonBox(height: 82, radius: 22),
          SizedBox(height: 14),
          AppSkeletonBox(height: 275, radius: 24),
        ],
      ),
    ),
  );
}
