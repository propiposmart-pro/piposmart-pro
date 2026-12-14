import 'package:piposmart_pro/screens/inventory/widgets/inventory_page_header.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_schedule_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';

class InventoryStockReminderCard extends StatelessWidget {
  const InventoryStockReminderCard({
    super.key,
    required this.enabled,
    required this.frequency,
    required this.schedule,
    required this.nextReminderLabel,
    required this.lastAdjustedLabel,
    required this.hasChanges,
    required this.isSaving,
    required this.onSave,
    required this.onEnabledChanged,
    required this.onFrequencyChanged,
    required this.onScheduleChanged,
  });

  final bool enabled;
  final String frequency;
  final String schedule;
  final String nextReminderLabel;
  final String lastAdjustedLabel;
  final bool hasChanges;
  final bool isSaving;
  final VoidCallback onSave;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<String> onFrequencyChanged;
  final ValueChanged<String> onScheduleChanged;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    padding: const EdgeInsets.all(16),
    decoration: AppDecorations.card(
      radius: 14,
      shadow: const [],
      border: Border.all(
        color: enabled ? AppPalette.primaryBorder : const Color(0xFFEDEFF3),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: enabled
                    ? AppPalette.primarySoft
                    : const Color(0xFFF4F5F7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 21,
                color: enabled ? AppPalette.primary : AppPalette.muted,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengingat Sesuaikan Stok',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Cocokkan stok fisik secara rutin',
                    style: TextStyle(fontSize: 11, color: AppPalette.muted),
                  ),
                ],
              ),
            ),
            Transform.scale(
              scale: .95,
              child: Switch(
                value: enabled,
                onChanged: onEnabledChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: AppPalette.primary,
                inactiveTrackColor: const Color(0xFFE4E7EB),
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Divider(height: 1, color: Color(0xFFF2F3F5)),
        ),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Jadwal Pengingat',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
            ),
            SizedBox(
              width: 140,
              child: DropdownButtonFormField<String>(
                initialValue: frequency,
                isDense: true,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE6EAF0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                      color: enabled
                          ? AppPalette.primaryBorderStrong
                          : const Color(0xFFE6EAF0),
                    ),
                  ),
                ),
                items: const ['Harian', 'Mingguan', 'Bulanan']
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(item, style: const TextStyle(fontSize: 13)),
                      ),
                    )
                    .toList(),
                onChanged: enabled
                    ? (value) {
                        if (value != null) onFrequencyChanged(value);
                      }
                    : null,
              ),
            ),
          ],
        ),
        if (enabled) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: AppPalette.primaryPale,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 17,
                  color: AppPalette.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    schedule,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w600,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => InventoryScheduleEditorSheet.show(
                    context,
                    frequency: frequency,
                    initialSchedule: schedule,
                    onSave: onScheduleChanged,
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.all(4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'ATUR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: AppFont.w700,
                      color: AppPalette.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _statusTile(
                  Icons.schedule_rounded,
                  'Berikutnya',
                  nextReminderLabel,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statusTile(
                  Icons.fact_check_outlined,
                  'Terakhir',
                  lastAdjustedLabel,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FA),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 17,
                color: AppPalette.primary,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Atur pengingat agar stok fisik rutin dicocokkan dengan stok di sistem.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: AppPalette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: hasChanges && !isSaving ? onSave : null,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: AppPalette.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFE6E9ED),
              disabledForegroundColor: AppPalette.muted,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: isSaving
                ? const InventoryShimmerBox(
                    width: 74,
                    height: 12,
                    color: Colors.white,
                  )
                : Text(
                    hasChanges ? 'SIMPAN PENGATURAN' : 'PENGATURAN TERSIMPAN',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                    ),
                  ),
          ),
        ),
      ],
    ),
  );

  Widget _statusTile(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(10),
      boxShadow: kPipoCardShadow,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppPalette.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: AppFont.w700,
                  color: AppPalette.muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.25,
                  fontWeight: AppFont.w600,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
