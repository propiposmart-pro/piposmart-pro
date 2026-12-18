part of '../analisa_omset_screen.dart';

/// Skeleton shimmer yang meniru susunan layar Analisa Omset.

class _AnalisaOmsetSkeleton extends StatelessWidget {
  const _AnalisaOmsetSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const AppSkeletonBox(height: 190, radius: 26),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(child: AppSkeletonBox(height: 66, radius: 18)),
              SizedBox(width: 10),
              Expanded(child: AppSkeletonBox(height: 66, radius: 18)),
            ],
          ),
          const SizedBox(height: 10),
          const AppSkeletonBox(height: 66, radius: 18),
          const SizedBox(height: 28),
          const AppSkeletonBox(height: 180, radius: 22),
          const SizedBox(height: 28),
          for (var i = 0; i < 4; i++) ...[
            const AppSkeletonBox(height: 74, radius: 18),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
