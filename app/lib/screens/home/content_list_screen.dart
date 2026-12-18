import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/content_banner_model.dart';
import 'package:piposmart_pro/providers/content_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'content_detail_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

enum ContentListFilter { all, promo, informasi }

class ContentListScreen extends StatefulWidget {
  const ContentListScreen({super.key});

  @override
  State<ContentListScreen> createState() => _ContentListScreenState();
}

class _ContentListScreenState extends State<ContentListScreen> {
  ContentListFilter _filter = ContentListFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ContentProvider>();
      if (provider.items.isEmpty) {
        provider.fetchContent();
      }
    });
  }

  List<ContentBannerModel> _filteredItems(ContentProvider provider) {
    switch (_filter) {
      case ContentListFilter.promo:
        return provider.promos;
      case ContentListFilter.informasi:
        return provider.infos;
      case ContentListFilter.all:
        return provider.items;
    }
  }

  String _resolveImageUrl(String path) {
    return ApiClient.resolveImageVariantUrl(path, width: 640);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Promo & Informasi',
          style: TextStyle(
            fontWeight: AppFont.w700,
            fontSize: 17,
            color: AppPalette.ink,
          ),
        ),
      ),
      body: Consumer<ContentProvider>(
        builder: (context, provider, _) {
          final items = _filteredItems(provider);

          if (provider.isLoading && provider.items.isEmpty) {
            return const _ContentListSkeleton();
          }

          return RefreshIndicator(
            color: AppPalette.primary,
            onRefresh: () => provider.fetchContent(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedFilterHeader(
                    minHeight: 46,
                    maxHeight: 46,
                    child: Container(
                      color: Colors.white,
                      child: _FilterBar(
                        selected: _filter,
                        onChanged: (value) => setState(() => _filter = value),
                      ),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 14)),
                if (items.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text(
                        'Belum ada konten untuk kategori ini',
                        style: TextStyle(
                          color: Colors.grey,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = items[index];
                        return _ContentListCard(
                          item: item,
                          imageUrl: _resolveImageUrl(item.imageUrl),
                        );
                      }, childCount: items.length),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PinnedFilterHeader extends SliverPersistentHeaderDelegate {
  final double minHeight;
  final double maxHeight;
  final Widget child;

  const _PinnedFilterHeader({
    required this.minHeight,
    required this.maxHeight,
    required this.child,
  });

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _PinnedFilterHeader oldDelegate) {
    return minHeight != oldDelegate.minHeight ||
        maxHeight != oldDelegate.maxHeight ||
        child != oldDelegate.child;
  }
}

class _FilterBar extends StatelessWidget {
  final ContentListFilter selected;
  final ValueChanged<ContentListFilter> onChanged;

  const _FilterBar({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget tab(ContentListFilter f, String label) => _FilterChip(
      label: label,
      active: selected == f,
      onTap: () => onChanged(f),
    );
    return Row(
      children: [
        tab(ContentListFilter.all, 'SEMUA'),
        tab(ContentListFilter.promo, 'PROMO'),
        tab(ContentListFilter.informasi, 'INFORMASI'),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppPalette.primary : const Color(0xFFE9EDF2),
                width: active ? 2.5 : 1,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? AppPalette.primary : AppPalette.ink,
              fontWeight: AppFont.w700,
              fontSize: 12,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }
}

class _ContentListCard extends StatelessWidget {
  final ContentBannerModel item;
  final String imageUrl;

  const _ContentListCard({required this.item, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ContentDetailScreen(content: item),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset(
                      'assets/asset_piposmartPro/logos/Refined_Piposmart_Pro_red_monogram.png',
                      width: 34,
                      height: 34,
                      cacheWidth: 102,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: AppFont.w700,
                              height: 1.25,
                              color: AppPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat(
                              'dd-MM-yyyy HH:mm',
                            ).format(item.publishedAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (item.summary.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF4A5563),
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: AppCachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: const ColoredBox(color: Color(0xFFF3F4F6)),
                      errorWidget: Container(
                        color: const Color(0xFFF3F4F6),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.image_not_supported_outlined,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContentListSkeleton extends StatelessWidget {
  const _ContentListSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Row(
            children: const [
              AppSkeletonBox(width: 78, height: 36, radius: 999),
              SizedBox(width: 10),
              AppSkeletonBox(width: 70, height: 36, radius: 999),
              SizedBox(width: 10),
              AppSkeletonBox(width: 92, height: 36, radius: 999),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(
            4,
            (_) => Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSkeletonBox(height: 180, radius: 18),
                  Padding(
                    padding: EdgeInsets.fromLTRB(14, 14, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppSkeletonBox(width: 70, height: 22, radius: 999),
                        SizedBox(height: 10),
                        AppSkeletonBox(height: 16, radius: 8),
                        SizedBox(height: 8),
                        AppSkeletonBox(height: 12, radius: 8),
                        SizedBox(height: 6),
                        AppSkeletonBox(width: 100, height: 11, radius: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
