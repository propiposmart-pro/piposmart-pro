part of '../attendance_dashboard_screen.dart';

class _DashboardHeader extends StatelessWidget {
  final DateTime selectedMonth;
  final VoidCallback onCalendarTap;

  const _DashboardHeader({
    required this.selectedMonth,
    required this.onCalendarTap,
  });

  @override
  Widget build(BuildContext context) => ManagementCard(
    child: Row(
      children: [
        const ManagementIconTile(icon: Icons.fact_check_outlined),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Periode Kehadiran',
                style: TextStyle(color: AppPalette.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat('MMMM yyyy', 'id_ID').format(selectedMonth),
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 16,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Pilih bulan',
          onPressed: onCalendarTap,
          icon: const Icon(Icons.calendar_today_outlined, size: 20),
          color: AppPalette.primary,
        ),
      ],
    ),
  );
}
