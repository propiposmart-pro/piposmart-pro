import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/work_log_provider.dart';
import 'package:piposmart_pro/screens/operational/employee/work_log/widgets/work_log_employee_card.dart';
import 'package:piposmart_pro/screens/operational/employee/work_log/widgets/work_log_info_state.dart';
import 'package:piposmart_pro/screens/operational/employee/work_log/widgets/work_log_shimmer.dart';
import 'package:flutter/material.dart';

class WorkLogEmployeePicker extends StatelessWidget {
  const WorkLogEmployeePicker({super.key, required this.workLog});

  final WorkLogProvider workLog;

  @override
  Widget build(BuildContext context) {
    if (workLog.isLoading && workLog.employees.isEmpty) {
      return const WorkLogEmployeePickerShimmer();
    }

    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: workLog.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          const ManagementCard(
            child: Row(
              children: [
                ManagementIconTile(icon: Icons.auto_graph_rounded),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aktivitas Tim',
                        style: TextStyle(
                          color: AppPalette.ink,
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Pilih karyawan untuk melihat aktivitas kerjanya.',
                        style: TextStyle(color: AppPalette.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Daftar Karyawan',
            style: TextStyle(
              color: AppPalette.ink,
              fontWeight: AppFont.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          if (workLog.errorMessage != null && workLog.employees.isEmpty)
            WorkLogInfoState(
              icon: Icons.cloud_off_rounded,
              title: 'Data karyawan tidak dapat dimuat',
              message: workLog.errorMessage!,
            )
          else if (workLog.employees.isEmpty)
            const WorkLogInfoState(
              icon: Icons.groups_outlined,
              imagePath: 'assets/no-data/empty_employee_performance.webp',
              title: 'Belum ada karyawan',
              message:
                  'Tambahkan karyawan terlebih dahulu dari menu Data Karyawan.',
            )
          else
            ...workLog.employees.map(
              (employee) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WorkLogEmployeeCard(
                  employee: employee,
                  onTap: () => workLog.selectEmployee(employee),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
