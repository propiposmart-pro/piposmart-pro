import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'piutang_common.dart';
import 'piutang_ring_painter.dart';

class PiutangHeroCard extends StatelessWidget {
  final double tempo;
  final double belum;
  final int pelanggan;
  const PiutangHeroCard(this.tempo, this.belum, this.pelanggan, {super.key});

  @override
  Widget build(BuildContext context) {
    final total = tempo + belum;
    final tempoFlex = total <= 0 ? 1 : (tempo / total * 1000).round();
    final belumFlex = total <= 0 ? 1 : 1000 - tempoFlex;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppPalette.primaryDeep, AppPalette.primary],
        ),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -15,
            bottom: -15,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.1,
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 140,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Total Piutang Pelanggan',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$pelanggan Pelanggan',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: total),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    piutangRp.format(v),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.update_rounded,
                    size: 13,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Data diperbarui hari ini',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      Expanded(
                        flex: tempoFlex,
                        child: Container(color: Colors.white),
                      ),
                      Expanded(
                        flex: belumFlex,
                        child: Container(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _legend('Jatuh Tempo', tempo, Colors.white),
                  const SizedBox(width: 16),
                  _legend(
                    'Belum Jatuh Tempo',
                    belum,
                    Colors.white.withValues(alpha: 0.5),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(String label, double value, Color dot) => Expanded(
    child: Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 10.5,
                ),
              ),
              Text(
                piutangRp.format(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
