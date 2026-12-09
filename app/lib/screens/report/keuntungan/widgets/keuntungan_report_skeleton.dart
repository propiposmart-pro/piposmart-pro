import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

class KeuntunganReportSkeleton extends StatelessWidget {
  const KeuntunganReportSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const AppShimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSkeletonBox(height: 300, radius: 24),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: AppSkeletonBox(height: 220, radius: 22)),
            SizedBox(width: 12),
            Expanded(child: AppSkeletonBox(height: 220, radius: 22)),
          ],
        ),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: AppSkeletonBox(height: 96, radius: 20)),
            SizedBox(width: 12),
            Expanded(child: AppSkeletonBox(height: 96, radius: 20)),
          ],
        ),
        SizedBox(height: 12),
        AppSkeletonBox(height: 96, radius: 20),
        SizedBox(height: 16),
        AppSkeletonBox(height: 260, radius: 24),
      ],
    ),
  );
}
