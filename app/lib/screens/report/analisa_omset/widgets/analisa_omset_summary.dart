part of '../analisa_omset_screen.dart';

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
  final VoidCallback? onInfo;

  const _SectionTitle({required this.title, this.hint, this.onInfo});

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
        if (onInfo != null)
          InkWell(
            onTap: onInfo,
            borderRadius: BorderRadius.circular(16),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppPalette.muted,
              ),
            ),
          ),
      ],
    );
  }
}

/// Daftar ringkasan detail tanpa kotak per item: baris dipisah garis tipis.

class _MetricGrid extends StatelessWidget {
  final List<Widget> tiles;

  const _MetricGrid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
      child: Column(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            tiles[i],
            if (i < tiles.length - 1)
              const Divider(height: 1, thickness: 1, color: Color(0xFFF1F3F7)),
          ],
        ],
      ),
    );
  }
}

/// Baris ringkasan detail: ikon, label di kiri, nilai di kanan.

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _MetricTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  color: AppPalette.muted,
                  fontSize: 12.5,
                  fontWeight: AppFont.w400,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 14,
                  fontWeight: AppFont.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Penjelasan semua baris detail Analisa Omset, memakai dialog info yang sama
/// dengan Ringkasan Penjualan.
void showAnalisaOmsetDetailInfo(BuildContext context) {
  showInfoDialog(
    context,
    title: 'Penjelasan',
    message:
        '1. Per transaksi\n'
        '   Rata-rata nilai satu transaksi di bulan ini, yaitu total omset '
        'dibagi jumlah transaksi.\n\n'
        '2. Kontribusi\n'
        '   Persentase omset bulan ini dibandingkan total omset semua bulan '
        'yang ditampilkan.\n\n'
        '3. Rata-rata omset/bulan\n'
        '   Rata-rata omset per bulan dari semua bulan yang ditampilkan, '
        'yaitu total omset dibagi jumlah bulan.\n\n'
        '4. Vs bulan lalu\n'
        '   Selisih omset bulan ini dengan bulan sebelumnya dalam rupiah. '
        'Tanda + berarti naik, tanda - berarti turun. Tidak tampil untuk '
        'bulan paling awal.',
  );
}
