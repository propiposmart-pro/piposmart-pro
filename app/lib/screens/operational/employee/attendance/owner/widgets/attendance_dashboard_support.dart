part of '../attendance_dashboard_screen.dart';

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: isSelected ? AppPalette.primary : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected ? AppPalette.primary : const Color(0xFFE2E8F0),
        ),
        boxShadow: isSelected ? AppShadows.colored(AppPalette.primary) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : const Color(0xFF64748B),
          fontSize: 12,
          fontWeight: isSelected ? AppFont.w800 : AppFont.w600,
        ),
      ),
    ),
  );
}

class _LeaveApprovalTile extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _LeaveApprovalTile({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEDEFF3)),
          boxShadow: AppShadows.cardSoft,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppPalette.primarySoft, Color(0xFFFFE3D8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.mark_email_unread_rounded,
                color: AppPalette.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pengajuan Izin',
                    style: TextStyle(
                      color: AppPalette.ink,
                      fontSize: 14,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count > 0
                        ? '$count permohonan perlu persetujuan'
                        : 'Tidak ada permohonan baru',
                    style: const TextStyle(
                      color: AppPalette.muted,
                      fontSize: 11,
                      fontWeight: AppFont.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.primary,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppShadows.colored(AppPalette.primary),
                ),
                child: Text(
                  '$count Baru',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppPalette.muted,
              size: 20,
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyRoster extends StatelessWidget {
  const _EmptyRoster();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFEDEFF3)),
    ),
    child: Column(
      children: [
        const EmptyArt(
          asset: 'assets/no-data/empty_attendance.webp',
          size: 160,
        ),
        const SizedBox(height: 12),
        const Text(
          'Tidak Ada Data Karyawan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 13,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tidak ditemukan karyawan sesuai kata kunci atau filter status.',
          style: TextStyle(
            color: AppPalette.muted,
            fontSize: 11,
            fontWeight: AppFont.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}
