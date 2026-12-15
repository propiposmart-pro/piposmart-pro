import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/summary_provider.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/transaksi/transaksi_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/responsive_center.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key});

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SummaryProvider>().fetchSummaryData();
    });
  }

  @override
  Widget build(BuildContext context) {
    // key = kategori di provider & detail; title = label di kartu.
    const cards = [
      _SummaryCardData(
        key: 'Pesanan Terlambat',
        title: 'Terlambat',
        subtitle: 'Pesanan yang telat diselesaikan',
        colors: [Color(0xFFE0455F), Color(0xFFC8193A)],
        icon: Icons.assignment_late_outlined,
      ),
      _SummaryCardData(
        key: 'Harus Selesai',
        title: 'Harus Selesai',
        subtitle: 'Pesanan yang harus selesai hari ini',
        colors: [Color(0xFFF7A34B), Color(0xFFE8803A)],
        icon: Icons.event_available_outlined,
      ),
      _SummaryCardData(
        key: 'Selesai',
        title: 'Selesai',
        subtitle: 'Pesanan yang telah diselesaikan hari ini',
        colors: [Color(0xFF4CBF7A), Color(0xFF2E9E61)],
        icon: Icons.check_circle_outline_rounded,
      ),
      _SummaryCardData(
        key: 'Baru Masuk',
        title: 'Baru Masuk',
        subtitle: 'Pesanan aktif yang masuk hari ini',
        colors: [Color(0xFF5B8DEF), Color(0xFF3A6BD6)],
        icon: Icons.inventory_2_outlined,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: false,
        title: Image.asset(
          'assets/asset_piposmartPro/logos/logo_piposmart_pro_wordmark.webp',
          height: 44,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
        ),
      ),
      body: Consumer<SummaryProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const SummaryDashboardSkeleton();
          }

          return RefreshIndicator(
            onRefresh: () => provider.fetchSummaryData(),
            child: ResponsiveCenter(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
                children: [
                  _buildGreeting(context),
                  const SizedBox(height: 14),
                  for (final card in cards)
                    _buildSummaryCard(
                      data: card,
                      count: provider.counts[card.key] ?? 0,
                      onTap: () => _navigateToDetail(context, card.key),
                    ),
                  const SizedBox(height: 4),
                  _buildInfoNote(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGreeting(BuildContext context) {
    final outletName = context.watch<AppProvider>().outlet?.nama.trim() ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE9EDF2)),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Row(
        children: [
          Image.asset(
            MascotAssets.robot,
            width: 44,
            height: 44,
            cacheWidth: 132,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  outletName.isEmpty ? 'Hai, Juragan' : 'Hai, $outletName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Semangat menyelesaikan pesanan hari ini!',
                  style: TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToDetail(BuildContext context, String category) {
    const keys = {
      'Pesanan Terlambat': 'terlambat',
      'Harus Selesai': 'harus_selesai',
      'Selesai': 'selesai',
      'Baru Masuk': 'baru_masuk',
    };
    const titles = {
      'Selesai': 'Selesai Hari Ini',
      'Baru Masuk': 'Pesanan Baru Masuk',
    };
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransaksiScreen(
          category: keys[category],
          title: titles[category] ?? category,
        ),
      ),
    ).then((_) {
      if (context.mounted) context.read<SummaryProvider>().fetchSummaryData();
    });
  }

  Widget _buildSummaryCard({
    required _SummaryCardData data,
    required int count,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      height: 120,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: data.colors,
        ),
        boxShadow: AppShadows.colored(data.colors.last),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned(
                right: -14,
                bottom: -22,
                child: Icon(
                  data.icon,
                  size: 104,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 70, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          data.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: AppFont.w700,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      data.subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 11,
                        fontWeight: AppFont.w500,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: AppFont.w800,
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 3),
                          child: Text(
                            'Pesanan',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: AppFont.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoNote() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.shade100),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.green.shade800, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              "Semua ringkasan data layanan yang diambil hari ini dan akan tereset di hari selanjutnya.",
              style: TextStyle(fontSize: 11, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCardData {
  final String key;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final IconData icon;

  const _SummaryCardData({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.icon,
  });
}
