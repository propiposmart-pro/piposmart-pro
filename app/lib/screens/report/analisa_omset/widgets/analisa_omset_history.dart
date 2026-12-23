part of '../analisa_omset_screen.dart';

class _HistoryTile extends StatelessWidget {
  final AnalisaOmsetItem item;
  final List<AnalisaOmsetItem> allItems;
  final int index;
  final double maxValue;
  final bool showGrowth;
  final bool selected;
  final VoidCallback onTap;

  const _HistoryTile({
    required this.item,
    required this.allItems,
    required this.index,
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
    final month = _shortMonth(item.periode);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppPalette.primary : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppPalette.primary
                            : AppPalette.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        month,
                        style: TextStyle(
                          color: selected ? Colors.white : AppPalette.primary,
                          fontSize: 12,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            style: const TextStyle(
                              color: AppPalette.ink,
                              fontSize: 14,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (showGrowth)
                            Row(
                              children: [
                                Icon(
                                  up
                                      ? Icons.arrow_upward_rounded
                                      : down
                                      ? Icons.arrow_downward_rounded
                                      : Icons.remove_rounded,
                                  size: 12,
                                  color: color,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '${_signed(item.growthPersen)}% vs bulan lalu',
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 12,
                                    fontWeight: AppFont.w600,
                                  ),
                                ),
                              ],
                            )
                          else
                            const Text(
                              'Bulan pertama',
                              style: TextStyle(
                                color: AppPalette.muted,
                                fontSize: 12,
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
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (allItems.length > 1) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var j = 0; j < allItems.length; j++)
                        if (j != index) _compareChip(allItems[j]),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Persen bulan ini terhadap satu bulan lain.
  Widget _compareChip(AnalisaOmsetItem other) {
    final pct = other.totalOmset == 0
        ? null
        : (item.totalOmset - other.totalOmset) / other.totalOmset * 100;
    final up = pct != null && pct > 0;
    final down = pct != null && pct < 0;
    final color = up
        ? AppPalette.success
        : down
        ? AppPalette.danger
        : AppPalette.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        pct == null
            ? 'vs ${_shortMonth(other.periode)} –'
            : 'vs ${_shortMonth(other.periode)} ${_signed(pct)}%',
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: AppFont.w700,
        ),
      ),
    );
  }
}
