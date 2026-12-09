import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

class InventoryAnalyticsSkeleton extends StatelessWidget {
  const InventoryAnalyticsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: const [
      AppShimmer(child: AppSkeletonBox(height: 72, radius: 15)),
      SizedBox(height: 16),
      Row(
        children: [
          Expanded(child: AppShimmer(child: AppSkeletonBox(height: 110))),
          SizedBox(width: 8),
          Expanded(child: AppShimmer(child: AppSkeletonBox(height: 110))),
          SizedBox(width: 8),
          Expanded(child: AppShimmer(child: AppSkeletonBox(height: 110))),
        ],
      ),
      SizedBox(height: 24),
      AppShimmer(child: AppSkeletonBox(width: 210, height: 18)),
      SizedBox(height: 12),
      AppShimmer(child: AppSkeletonBox(height: 132, radius: 15)),
      SizedBox(height: 9),
      AppShimmer(child: AppSkeletonBox(height: 132, radius: 15)),
    ],
  );
}
