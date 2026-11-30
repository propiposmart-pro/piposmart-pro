import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class InventoryScheduleEditorSheet extends StatefulWidget {
  const InventoryScheduleEditorSheet({
    super.key,
    required this.frequency,
    required this.initialSchedule,
    required this.onSave,
  });

  final String frequency;
  final String initialSchedule;
  final ValueChanged<String> onSave;

  static Future<void> show(
    BuildContext context, {
    required String frequency,
    required String initialSchedule,
    required ValueChanged<String> onSave,
  }) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => InventoryScheduleEditorSheet(
      frequency: frequency,
      initialSchedule: initialSchedule,
      onSave: onSave,
    ),
  );

  @override
  State<InventoryScheduleEditorSheet> createState() =>
      _InventoryScheduleEditorSheetState();
}

class _InventoryScheduleEditorSheetState
    extends State<InventoryScheduleEditorSheet> {
  final _monthDayController = TextEditingController(text: '1');
  String _selectedDay = 'Senin';
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);

  @override
  void initState() {
    super.initState();
    final time = RegExp(r'(\d{2}):(\d{2})').firstMatch(widget.initialSchedule);
    _time = TimeOfDay(
      hour: int.tryParse(time?.group(1) ?? '') ?? 9,
      minute: int.tryParse(time?.group(2) ?? '') ?? 0,
    );
    final weekday = RegExp(
      r'Setiap (Senin|Selasa|Rabu|Kamis|Jumat|Sabtu|Minggu)',
    ).firstMatch(widget.initialSchedule);
    _selectedDay = weekday?.group(1) ?? 'Senin';
    _monthDayController.text =
        RegExp(r'tanggal (\d+)').firstMatch(widget.initialSchedule)?.group(1) ??
        '1';
  }

  @override
  void dispose() {
    _monthDayController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE4E7EB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Atur Jadwal Pengingat',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Pilih waktu yang paling nyaman untuk pengecekan stok.',
                        style: TextStyle(fontSize: 9, color: AppPalette.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF4F5F7),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8F5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppPalette.primaryBorder),
              ),
              child: Column(
                children: [
                  const Text(
                    'Jam pengingat',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 9),
                  InkWell(
                    onTap: _pickTime,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppPalette.primaryBorderStrong,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 22,
                            color: AppPalette.primary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: AppFont.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppPalette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (widget.frequency == 'Mingguan') ...[
              const Text(
                'Hari pengingat',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 9),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.4,
                children: [
                  'Senin',
                  'Selasa',
                  'Rabu',
                  'Kamis',
                  'Jumat',
                  'Sabtu',
                  'Minggu',
                ].map(_dayChoice).toList(),
              ),
            ] else if (widget.frequency == 'Bulanan') ...[
              const Text(
                'Tanggal pengingat',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 9),
              TextField(
                controller: _monthDayController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '1–28',
                  suffixText: 'setiap bulan',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ] else
              const Text(
                'Pengingat akan dikirim setiap hari pada jam yang dipilih.',
                style: TextStyle(fontSize: 11, color: AppPalette.muted),
              ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('SIMPAN JADWAL'),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dayChoice(String day) {
    final selected = _selectedDay == day;
    return InkWell(
      onTap: () => setState(() => _selectedDay = day),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFE3D8) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppPalette.primary : const Color(0xFFE6EAF0),
          ),
        ),
        child: Text(
          day,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? AppFont.w700 : AppFont.w500,
            color: selected ? AppPalette.primary : AppPalette.ink,
          ),
        ),
      ),
    );
  }

  void _save() {
    final time =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    if (widget.frequency == 'Bulanan') {
      final day = int.tryParse(_monthDayController.text);
      if (day == null || day < 1 || day > 28) return;
      widget.onSave('Setiap tanggal $day, $time');
    } else if (widget.frequency == 'Harian') {
      widget.onSave('Setiap Hari, $time');
    } else {
      widget.onSave('Setiap $_selectedDay, $time');
    }
    Navigator.pop(context);
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'PILIH JAM PENGINGAT',
      confirmText: 'PILIH',
      cancelText: 'BATAL',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: AppPalette.primary),
          ),
          child: child!,
        ),
      ),
    );
    if (selected != null && mounted) setState(() => _time = selected);
  }
}
