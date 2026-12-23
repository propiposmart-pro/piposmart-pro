import 'package:piposmart_pro/core/theme/app_palette.dart';
part of '../customer_list_screen.dart';

class _CustomerAccessDenied extends StatelessWidget {
  const _CustomerAccessDenied();

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.chevron_left, size: 30),
        ),
        title: const Text('Pelanggan'),
        centerTitle: true,
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 52,
                color: AppPalette.primary,
              ),
              SizedBox(height: 16),
              Text(
                'Akses pelanggan tidak tersedia',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 17,
                  fontWeight: AppFont.w800,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Minta pemilik outlet memberikan izin Lihat pada modul Pelanggan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppPalette.muted, height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulkDeleteResultSheet extends StatelessWidget {
  final int successCount;
  final int failedCount;
  final List<Map<String, dynamic>> results;

  const _BulkDeleteResultSheet({
    required this.successCount,
    required this.failedCount,
    required this.results,
  });

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).viewPadding.bottom;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + bottomSafe),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Hasil Hapus',
            style: TextStyle(fontSize: 20, fontWeight: AppFont.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SummaryBadge(
                label: 'Terhapus',
                value: '$successCount',
                color: Colors.green,
              ),
              _SummaryBadge(
                label: 'Gagal',
                value: '$failedCount',
                color: Colors.redAccent,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = results[index];
                final status = item['status']?.toString() ?? '';
                final nama = item['nama']?.toString() ?? '-';
                final id = item['id']?.toString() ?? '-';
                final reason = item['reason']?.toString() ?? '';
                final tone = status == 'deleted'
                    ? Colors.green
                    : Colors.redAccent;
                final label = status == 'deleted' ? 'Terhapus' : 'Gagal';
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              nama,
                              style: const TextStyle(fontWeight: AppFont.w700),
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(
                              color: tone,
                              fontSize: 12,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        id,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      if (reason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          reason,
                          style: TextStyle(fontSize: 12, color: tone),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Text('SELESAI'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppPalette.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: AppPalette.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImportResultSheet extends StatelessWidget {
  final int successCount;
  final int skippedCount;
  final int failedCount;
  final List<Map<String, dynamic>> results;

  const _ImportResultSheet({
    required this.successCount,
    required this.skippedCount,
    required this.failedCount,
    required this.results,
  });

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).viewPadding.bottom;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + bottomSafe),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Hasil Import',
            style: TextStyle(fontSize: 20, fontWeight: AppFont.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SummaryBadge(
                label: 'Berhasil',
                value: '$successCount',
                color: Colors.green,
              ),
              _SummaryBadge(
                label: 'Skip',
                value: '$skippedCount',
                color: AppPalette.primary,
              ),
              _SummaryBadge(
                label: 'Gagal',
                value: '$failedCount',
                color: Colors.redAccent,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = results[index];
                final status = item['status']?.toString() ?? '';
                final nama = item['nama']?.toString() ?? '-';
                final phone = item['no_hp']?.toString() ?? '-';
                final reason = item['reason']?.toString() ?? '';
                final tone = switch (status) {
                  'created' => Colors.green,
                  'skipped' => Colors.orange,
                  _ => Colors.redAccent,
                };
                final label = switch (status) {
                  'created' => 'Berhasil',
                  'skipped' => 'Skip',
                  _ => 'Gagal',
                };
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              nama,
                              style: const TextStyle(fontWeight: AppFont.w700),
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(
                              color: tone,
                              fontSize: 12,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        phone,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      if (reason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          reason,
                          style: TextStyle(fontSize: 12, color: tone),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Text('SELESAI'),
            ),
          ),
        ],
      ),
    );
  }
}
