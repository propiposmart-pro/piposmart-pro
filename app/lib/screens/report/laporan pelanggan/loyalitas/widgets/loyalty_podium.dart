import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

import 'loyalty_format.dart';

/// Podium 3 besar. Urutan tampil 2 - 1 - 3 seperti podium.
class LoyaltyPodium extends StatelessWidget {
  final List<TopCustomerItem> items;
  final ValueChanged<TopCustomerItem> onTap;

  const LoyaltyPodium({super.key, required this.items, required this.onTap});

  TopCustomerItem? _at(int rank) =>
      items.length >= rank ? items[rank - 1] : null;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
      decoration: loyaltyCardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: _slot(_at(2), 2)),
          Expanded(child: _slot(_at(1), 1)),
          Expanded(child: _slot(_at(3), 3)),
        ],
      ),
    );
  }

  Widget _slot(TopCustomerItem? item, int rank) {
    if (item == null) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(item),
      child: _PodiumSlot(item: item, rank: rank),
    );
  }
}

class _PodiumSlot extends StatelessWidget {
  final TopCustomerItem item;
  final int rank;

  const _PodiumSlot({required this.item, required this.rank});

  @override
  Widget build(BuildContext context) {
    final color = loyaltyRankColor(rank);
    final isFirst = rank == 1;
    final blockHeight = switch (rank) {
      1 => 78.0,
      2 => 60.0,
      _ => 48.0,
    };
    final avatar = isFirst ? 68.0 : 58.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        isFirst
            ? Padding(
                padding: const EdgeInsets.only(top: 18),
                child: _AnimatedTopAvatar(
                  item: item,
                  avatar: avatar,
                  color: color,
                ),
              )
            : _CustomerAvatar(item: item, avatar: avatar, color: color),
        const SizedBox(height: 10),
        Text(
          item.nama,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            loyaltyRupiah.format(item.totalNominal),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: AppFont.w800,
              color: AppPalette.primary,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${item.totalOrder} transaksi',
            style: const TextStyle(
              fontSize: 9,
              fontWeight: AppFont.w600,
              color: AppPalette.muted,
            ),
          ),
        ),
        const SizedBox(height: 9),
        Container(
          width: double.infinity,
          height: blockHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.35),
                color.withValues(alpha: 0.12),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          ),
          child: Text(
            '$rank',
            style: TextStyle(
              fontSize: isFirst ? 32 : 24,
              fontWeight: AppFont.w900,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomerAvatar extends StatelessWidget {
  final TopCustomerItem item;
  final double avatar;
  final Color color;

  const _CustomerAvatar({
    required this.item,
    required this.avatar,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: avatar,
    height: avatar,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: 0.15),
      border: Border.all(color: color, width: 2),
    ),
    child: ClipOval(
      child: Image.asset(
        customerAvatarAsset(item.jenisKelamin),
        width: avatar,
        height: avatar,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Center(
          child: Text(
            loyaltyInitials(item.nama),
            style: TextStyle(
              fontSize: 15,
              fontWeight: AppFont.w800,
              color: color,
            ),
          ),
        ),
      ),
    ),
  );
}

class _AnimatedTopAvatar extends StatefulWidget {
  final TopCustomerItem item;
  final double avatar;
  final Color color;

  const _AnimatedTopAvatar({
    required this.item,
    required this.avatar,
    required this.color,
  });

  @override
  State<_AnimatedTopAvatar> createState() => _AnimatedTopAvatarState();
}

class _AnimatedTopAvatarState extends State<_AnimatedTopAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: widget.avatar + 10,
            height: widget.avatar + 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0xFFFF6D00,
                  ).withValues(alpha: 0.16 + (_controller.value * 0.16)),
                  blurRadius: 12 + (_controller.value * 6),
                  spreadRadius: 2 + (_controller.value * 2),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 1 + (_controller.value * 0.02),
            child: _CustomerAvatar(
              item: widget.item,
              avatar: widget.avatar,
              color: widget.color,
            ),
          ),
          Positioned(
            top: -22 - (_controller.value * 3),
            child: const Text('👑', style: TextStyle(fontSize: 22)),
          ),
        ],
      ),
    );
  }
}
