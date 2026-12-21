import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

class OwnerProfileSkeleton extends StatelessWidget {
  final bool isEditMode;
  final double bottomSafe;

  const OwnerProfileSkeleton({
    super.key,
    required this.isEditMode,
    required this.bottomSafe,
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                25,
                25,
                25,
                (isEditMode ? 196.0 : 146.0) + bottomSafe,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSkeletonBox(
                    width: isEditMode ? 120 : 92,
                    height: 14,
                    radius: 99,
                  ),
                  const SizedBox(height: 20),
                  for (var i = 0; i < 4; i++) ...[
                    const AppSkeletonBox(height: 74, radius: 24),
                    const SizedBox(height: 16),
                  ],
                  if (isEditMode) ...[
                    const SizedBox(height: 14),
                    AppSkeletonBox(
                      width: MediaQuery.of(context).size.width,
                      height: 1,
                      radius: 0,
                    ),
                    const SizedBox(height: 20),
                    const AppSkeletonBox(height: 68, radius: 18),
                    const SizedBox(height: 20),
                    AppSkeletonBox(
                      width: MediaQuery.of(context).size.width,
                      height: 1,
                      radius: 0,
                    ),
                    const SizedBox(height: 20),
                    const AppSkeletonBox(height: 180, radius: 24),
                  ],
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: EdgeInsets.fromLTRB(25, 12, 25, 20 + bottomSafe),
            child: const AppSkeletonBox(
              width: double.infinity,
              height: 54,
              radius: 12,
            ),
          ),
        ],
      ),
    );
  }
}
