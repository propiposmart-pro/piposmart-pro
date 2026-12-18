import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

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
