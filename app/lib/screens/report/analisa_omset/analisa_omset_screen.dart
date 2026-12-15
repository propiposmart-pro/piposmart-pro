import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/analisa_omset_model.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

const _bulanSingkat = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _shortMonth(String periode) {
  final parts = periode.split('-');
  final m = parts.length == 2 ? int.tryParse(parts[1]) ?? 0 : 0;
  return m >= 1 && m <= 12 ? _bulanSingkat[m - 1] : '-';
}

/// Analisa Omset: total omset per bulan beserta pertumbuhannya.
class AnalisaOmsetScreen extends StatefulWidget {
  final String token;
  final int months;

  const AnalisaOmsetScreen({super.key, required this.token, this.months = 12});

  @override
  State<AnalisaOmsetScreen> createState() => _AnalisaOmsetScreenState();
}

class _AnalisaOmsetScreenState extends State<AnalisaOmsetScreen> {
  // Cache memori: data dipakai ulang selama masih segar, supaya tidak
  // memanggil backend setiap layar ini dibuka.
  static const _cacheTtl = Duration(minutes: 5);
  static final Map<String, List<AnalisaOmsetItem>> _memCache = {};
  static final Map<String, DateTime> _memCacheAt = {};

  List<AnalisaOmsetItem> _items = [];
  bool _loading = true;
  String? _error;
  int _selected = 0; // indeks di _items (0 = bulan terbaru)

  String get _url => '${ApiEndpoints.omsetGrowth}?months=${widget.months}';

  @override
  void initState() {
    super.initState();
    final cached = _memCache[_url];
    final at = _memCacheAt[_url];
    if (cached != null &&
        at != null &&
        DateTime.now().difference(at) < _cacheTtl) {
      _items = cached;
      _loading = false;
    } else {
      _fetch();
    }
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ApiClient.getWithCache(_url, token: widget.token);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Kesalahan server');
      }
      final data = (body['data'] ?? {}) as Map<String, dynamic>;
      final list = (data['items'] as List? ?? [])
          .map((e) => AnalisaOmsetItem.fromJson(e as Map<String, dynamic>))
          .toList();
      _memCache[_url] = list;
      _memCacheAt[_url] = DateTime.now();
      if (!mounted) return;
      setState(() {
        _items = list;
        _selected = 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 28),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Analisa Omset',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      body: RefreshIndicator(onRefresh: _fetch, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const _AnalisaOmsetSkeleton();
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Center(
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppPalette.muted),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _fetch,
              child: const Text('Coba lagi'),
            ),
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Text(
              'Belum ada data omset.',
              style: TextStyle(color: AppPalette.muted),
            ),
          ),
        ],
      );
    }

    final selected = _items[_selected];
    final total = _items.fold<double>(0, (sum, i) => sum + i.totalOmset);
    final active = _items.where((i) => i.totalOmset > 0).length;
    final average = active == 0 ? 0.0 : total / active;
    final best = _items.reduce((a, b) => a.totalOmset >= b.totalOmset ? a : b);
    final maxValue = best.totalOmset;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _HeroCard(
          item: selected,
          isLatest: _selected == 0,
          showGrowth: _selected != _items.length - 1,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: Icons.account_balance_wallet_rounded,
                color: AppPalette.primary,
                label: 'Total ${_items.length} bulan',
                value: CurrencyFormatter.formatToRupiah(total),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: Icons.equalizer_rounded,
                color: const Color(0xFF7C3AED),
                label: 'Rata-rata/bulan',
                value: CurrencyFormatter.formatToRupiah(average),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const SizedBox(height: 26),
        _SectionTitle(title: 'Grafik omset', hint: 'Tertinggi: ${best.label}'),
        const SizedBox(height: 12),
        _BarChart(
          items: _items,
          selected: _selected,
          onSelect: (i) => setState(() => _selected = i),
        ),
        const SizedBox(height: 26),
        const _SectionTitle(title: 'Riwayat pertumbuhan'),
        const SizedBox(height: 12),
        for (var i = 0; i < _items.length; i++)
          _HistoryTile(
            item: _items[i],
            maxValue: maxValue,
            showGrowth: i != _items.length - 1,
            selected: i == _selected,
            onTap: () => setState(() => _selected = i),
          ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  final AnalisaOmsetItem item;
  final bool isLatest;
  final bool showGrowth;

  const _HeroCard({
    required this.item,
    required this.isLatest,
    this.showGrowth = true,
  });

  @override
  Widget build(BuildContext context) {
    final up = item.growthPersen > 0;
    final down = item.growthPersen < 0;
    final trendColor = up
        ? AppPalette.success
        : down
        ? AppPalette.danger
        : AppPalette.muted;
    final icon = up
        ? Icons.trending_up_rounded
        : down
        ? Icons.trending_down_rounded
        : Icons.trending_flat_rounded;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppPalette.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: AppPalette.heroShadow,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
              if (isLatest) const _Pill(text: 'Terbaru'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            CurrencyFormatter.formatToRupiah(item.totalOmset),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: AppFont.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${item.totalTransaksi} transaksi',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          if (showGrowth) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 15, color: trendColor),
                      const SizedBox(width: 4),
                      Text(
                        '${_signed(item.growthPersen)}%',
                        style: TextStyle(
                          color: trendColor,
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'vs bulan lalu',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${_signedRupiah(item.growthNominal)} selisih omset',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: AppFont.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: AppFont.w700,
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final bool fullWidth;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D1B2A4A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: AppPalette.muted, fontSize: 11),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? hint;

  const _SectionTitle({required this.title, this.hint});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
        const Spacer(),
        if (hint != null)
          Text(
            hint!,
            style: const TextStyle(color: AppPalette.muted, fontSize: 11),
          ),
      ],
    );
  }
}

class _BarChart extends StatelessWidget {
  final List<AnalisaOmsetItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  const _BarChart({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    // Dari bulan terlama (kiri) ke terbaru (kanan).
    final ordered = items.reversed.toList();
    final maxValue = ordered.fold<double>(
      0,
      (m, i) => i.totalOmset > m ? i.totalOmset : m,
    );
    const barArea = 130.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D1B2A4A),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var k = 0; k < ordered.length; k++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(items.length - 1 - k),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: barArea,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                          width: 14,
                          height: maxValue == 0
                              ? 4
                              : (ordered[k].totalOmset / maxValue * barArea)
                                    .clamp(4.0, barArea),
                          decoration: BoxDecoration(
                            gradient: (items.length - 1 - k) == selected
                                ? const LinearGradient(
                                    colors: AppPalette.brandGradient,
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                  )
                                : null,
                            color: (items.length - 1 - k) == selected
                                ? null
                                : AppPalette.primaryBorder,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _shortMonth(ordered[k].periode),
                      maxLines: 1,
                      style: TextStyle(
                        color: (items.length - 1 - k) == selected
                            ? AppPalette.primary
                            : AppPalette.muted,
                        fontSize: 10,
                        fontWeight: (items.length - 1 - k) == selected
                            ? AppFont.w800
                            : AppFont.w600,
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

class _HistoryTile extends StatelessWidget {
  final AnalisaOmsetItem item;
  final double maxValue;
  final bool showGrowth;
  final bool selected;
  final VoidCallback onTap;

  const _HistoryTile({
    required this.item,
    required this.maxValue,
    this.showGrowth = true,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final up = item.growthPersen > 0;
    final down = item.growthPersen < 0;
    final color = up
        ? AppPalette.success
        : down
        ? AppPalette.danger
        : AppPalette.muted;
    final ratio = maxValue == 0 ? 0.0 : item.totalOmset / maxValue;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppPalette.primarySoft : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? AppPalette.primary : Colors.transparent,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ),
                    Text(
                      CurrencyFormatter.formatToRupiah(item.totalOmset),
                      style: const TextStyle(
                        color: AppPalette.ink,
                        fontSize: 13,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFF1F3F7),
                    valueColor: AlwaysStoppedAnimation(
                      selected ? AppPalette.primary : AppPalette.primaryAccent,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.totalTransaksi} transaksi',
                        style: const TextStyle(
                          color: AppPalette.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    if (showGrowth)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (up || down)
                              Icon(
                                up
                                    ? Icons.arrow_upward_rounded
                                    : Icons.arrow_downward_rounded,
                                size: 12,
                                color: color,
                              ),
                            Text(
                              '${_signed(item.growthPersen)}%',
                              style: TextStyle(
                                color: color,
                                fontSize: 11,
                                fontWeight: AppFont.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _signed(double v) {
  final s = v.abs().toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  if (v > 0) return '+$s';
  if (v < 0) return '-$s';
  return '0';
}

String _signedRupiah(double v) {
  final formatted = CurrencyFormatter.formatToRupiah(v.abs());
  if (v > 0) return '+$formatted';
  if (v < 0) return '-$formatted';
  return formatted;
}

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
