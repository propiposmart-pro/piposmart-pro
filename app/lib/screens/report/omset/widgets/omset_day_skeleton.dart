import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

/// Skeleton shimmer untuk halaman Laporan Penjualan (hari ini).
/// Bentuknya mengikuti layout asli: kartu total, tab, dan kartu rincian.
class OmsetDaySkeleton extends StatelessWidget {
  const OmsetDaySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // Kartu total penjualan
          Container(
            height: 150,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppPalette.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeletonBox(width: 120, height: 14, radius: 6),
                SizedBox(height: 12),
                AppSkeletonBox(width: 190, height: 34, radius: 8),
                Spacer(),
                AppSkeletonBox(width: 110, height: 30, radius: 999),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Tab Keuangan / Transaksi
          const AppSkeletonBox(height: 56, radius: 16),
          const SizedBox(height: 12),

          // Kartu rincian
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppSkeletonBox(width: 80, height: 14, radius: 6),
                const SizedBox(height: 18),
                for (var i = 0; i < 6; i++) ...[
                  const Row(
                    children: [
                      AppSkeletonBox(width: 150, height: 14, radius: 6),
                      Spacer(),
                      AppSkeletonBox(width: 80, height: 14, radius: 6),
                    ],
                  ),
                  const SizedBox(height: 22),
                ],
                const AppSkeletonBox(height: 1, radius: 0),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    AppSkeletonBox(width: 180, height: 16, radius: 6),
                    Spacer(),
                    AppSkeletonBox(width: 100, height: 16, radius: 6),
                  ],
                ),
                const SizedBox(height: 10),
                const AppSkeletonBox(width: 240, height: 12, radius: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
