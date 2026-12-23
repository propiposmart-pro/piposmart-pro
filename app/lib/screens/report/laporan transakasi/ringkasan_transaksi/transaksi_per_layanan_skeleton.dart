import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Skeleton halaman Transaksi Per Layanan. Susunannya mengikuti halaman
/// asli: filter, kartu total merah, kartu Ringkasan Layanan, lalu Analisis.
class TransaksiPerLayananSkeleton extends StatefulWidget {
  const TransaksiPerLayananSkeleton({super.key});

  @override
  State<TransaksiPerLayananSkeleton> createState() =>
      _TransaksiPerLayananSkeletonState();
}

class _TransaksiPerLayananSkeletonState
    extends State<TransaksiPerLayananSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _anim = Tween<double>(
      begin: -1.5,
      end: 1.5,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Kotak shimmer abu-abu. [onRed] dipakai di atas kartu merah.
  Widget _box({
    double? width,
    double height = 13,
    double radius = 8,
    bool onRed = false,
  }) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment(_anim.value - 1, 0),
            end: Alignment(_anim.value + 1, 0),
            colors: onRed
                ? const [
                    Color(0x33FFFFFF),
                    Color(0x59FFFFFF),
                    Color(0x33FFFFFF),
                  ]
                : const [
                    Color(0xFFE9ECF1),
                    Color(0xFFF6F7FA),
                    Color(0xFFE9ECF1),
                  ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F1B2A4A),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );

  Widget _filterBar() => Container(
    width: double.infinity,
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    alignment: Alignment.centerLeft,
    child: _box(width: 180, height: 14),
  );

  Widget _heroCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppPalette.primaryDeep, AppPalette.primary],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _box(width: 40, height: 40, radius: 12, onRed: true),
            const SizedBox(width: 12),
            _box(width: 180, height: 16, onRed: true),
          ],
        ),
        const SizedBox(height: 22),
        _box(width: 120, height: 12, onRed: true),
        const SizedBox(height: 10),
        _box(width: 200, height: 30, onRed: true),
        const SizedBox(height: 18),
        Row(
          children: [
            Flexible(
              child: _box(width: 96, height: 30, radius: 999, onRed: true),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: _box(width: 110, height: 30, radius: 999, onRed: true),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: _box(width: 100, height: 30, radius: 999, onRed: true),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _sectionTitle(double w) => Row(
    children: [
      _box(width: 40, height: 40, radius: 12),
      const SizedBox(width: 12),
      _box(width: w, height: 16),
    ],
  );

  Widget _statRow() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: [
        _box(width: 34, height: 34, radius: 10),
        const SizedBox(width: 12),
        _box(width: 130, height: 12),
        const Spacer(),
        _box(width: 50, height: 14),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _filterBar(),
        const SizedBox(height: 14),
        _heroCard(),
        const SizedBox(height: 22),
        _sectionTitle(150),
        const SizedBox(height: 12),
        _card(child: Column(children: [_statRow(), _statRow(), _statRow()])),
        const SizedBox(height: 22),
        _sectionTitle(110),
        const SizedBox(height: 12),
        _card(
          child: Column(
            children: [
              Row(
                children: [
                  _box(width: 120, height: 120, radius: 60),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      children: [
                        _box(height: 12),
                        const SizedBox(height: 12),
                        _box(height: 12),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _statRow(),
              _statRow(),
            ],
          ),
        ),
      ],
    );
  }
}
