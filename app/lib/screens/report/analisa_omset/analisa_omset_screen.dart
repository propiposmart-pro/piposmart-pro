import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/analisa_omset_model.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

/// Analisa Omset: total omset per bulan beserta pertumbuhannya.
class AnalisaOmsetScreen extends StatefulWidget {
  final String token;
  final int months;

  const AnalisaOmsetScreen({super.key, required this.token, this.months = 12});

  @override
  State<AnalisaOmsetScreen> createState() => _AnalisaOmsetScreenState();
}

class _AnalisaOmsetScreenState extends State<AnalisaOmsetScreen> {
  List<AnalisaOmsetItem> _items = [];
  bool _loading = true;
  String? _error;
  int _selected = 0; // indeks di _items (0 = bulan terbaru)

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final url = '${ApiEndpoints.omsetGrowth}?months=${widget.months}';
      final response = await ApiClient.getWithCache(url, token: widget.token);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Kesalahan server');
      }
      final data = (body['data'] ?? {}) as Map<String, dynamic>;
      final list = (data['items'] as List? ?? [])
          .map((e) => AnalisaOmsetItem.fromJson(e as Map<String, dynamic>))
          .toList();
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
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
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
      return const Center(child: CircularProgressIndicator());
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

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _HeroCard(item: selected, isLatest: _selected == 0),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: 'Total ${_items.length} bulan',
                value: CurrencyFormatter.formatToRupiah(total),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                label: 'Rata-rata / bulan aktif',
                value: CurrencyFormatter.formatToRupiah(average),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _StatTile(
          label: 'Bulan omset tertinggi',
          value:
              '${best.label} • ${CurrencyFormatter.formatToRupiah(best.totalOmset)}',
          fullWidth: true,
        ),
        const SizedBox(height: 18),
        _SectionTitle(title: 'Grafik omset', hint: 'Ketuk batang untuk detail'),
        const SizedBox(height: 10),
        _BarChart(
          items: _items,
          selected: _selected,
          onSelect: (i) => setState(() => _selected = i),
        ),
        const SizedBox(height: 18),
        const _SectionTitle(title: 'Riwayat pertumbuhan'),
        const SizedBox(height: 10),
        for (var i = 0; i < _items.length; i++)
          _HistoryTile(
            item: _items[i],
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

  const _HeroCard({required this.item, required this.isLatest});

  @override
  Widget build(BuildContext context) {
    final up = item.growthPersen > 0;
    final down = item.growthPersen < 0;
    final trendColor = up
        ? const Color(0xFFA7F3D0)
        : down
        ? const Color(0xFFFECACA)
        : Colors.white70;
    final trendIcon = up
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
        borderRadius: BorderRadius.circular(24),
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
              if (isLatest)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Terbaru',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            CurrencyFormatter.formatToRupiah(item.totalOmset),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: AppFont.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${item.totalTransaksi} transaksi',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(trendIcon, color: trendColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pertumbuhan vs bulan sebelumnya',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_signed(item.growthPersen)}%  •  ${_signedRupiah(item.growthNominal)}',
                        style: TextStyle(
                          color: trendColor,
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ],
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

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final bool fullWidth;

  const _StatTile({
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppPalette.muted, fontSize: 11),
          ),
          const SizedBox(height: 4),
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
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 15,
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
    // Grafik dari bulan terlama (kiri) ke terbaru (kanan).
    final ordered = items.reversed.toList();
    final maxValue = ordered.fold<double>(
      0,
      (m, i) => i.totalOmset > m ? i.totalOmset : m,
    );
    const chartHeight = 150.0;

    return Container(
      height: chartHeight + 46,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var k = 0; k < ordered.length; k++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(items.length - 1 - k),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: maxValue == 0
                            ? 4
                            : (ordered[k].totalOmset / maxValue * chartHeight)
                                  .clamp(4.0, chartHeight),
                        decoration: BoxDecoration(
                          color: (items.length - 1 - k) == selected
                              ? AppPalette.primary
                              : AppPalette.primaryAccent.withValues(
                                  alpha: 0.35,
                                ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ordered[k].label.split(' ').first.substring(0, 3),
                        style: const TextStyle(
                          color: AppPalette.muted,
                          fontSize: 10,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ],
                  ),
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
  final bool selected;
  final VoidCallback onTap;

  const _HistoryTile({
    required this.item,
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppPalette.primarySoft : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppPalette.primary : AppPalette.primaryBorder,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.totalTransaksi} transaksi',
                        style: const TextStyle(
                          color: AppPalette.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      CurrencyFormatter.formatToRupiah(item.totalOmset),
                      style: const TextStyle(
                        color: AppPalette.ink,
                        fontSize: 13,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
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
