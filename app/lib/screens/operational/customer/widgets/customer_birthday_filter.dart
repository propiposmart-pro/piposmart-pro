part of '../customer_list_screen.dart';

extension _CustomerBirthdayFilter on _CustomerListScreenState {
  Future<void> _openBirthdayFilter() async {
    var draftFilter = _birthdayFilter;
    var draftDate = _birthdayDate;
    var draftRange = _birthdayRange;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> selectDate() async {
            final selected = await showDatePicker(
              context: context,
              initialDate: draftDate ?? _today,
              firstDate: DateTime(_today.year - 1),
              lastDate: DateTime(_today.year + 2, 12, 31),
              helpText: 'Pilih tanggal ulang tahun',
            );
            if (selected != null) {
              setSheetState(() {
                draftDate = selected;
                draftFilter = _BirthdayFilter.date;
              });
            }
          }

          Future<void> selectRange() async {
            final selected = await showDateRangePicker(
              context: context,
              initialDateRange: draftRange,
              firstDate: DateTime(_today.year - 1),
              lastDate: DateTime(_today.year + 2, 12, 31),
              helpText: 'Pilih rentang ulang tahun',
            );
            if (selected != null) {
              setSheetState(() {
                draftRange = DateTimeRange(
                  start: DateTime(
                    selected.start.year,
                    selected.start.month,
                    selected.start.day,
                  ),
                  end: DateTime(
                    selected.end.year,
                    selected.end.month,
                    selected.end.day,
                  ),
                );
                draftFilter = _BirthdayFilter.range;
              });
            }
          }

          Widget option(
            _BirthdayFilter value,
            String label,
            IconData icon,
            VoidCallback onTap,
          ) {
            final selected = draftFilter == value;
            return InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppPalette.primarySoft
                      : const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? AppPalette.primary
                        : const Color(0xFFE7EBEF),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 19,
                      color: selected ? AppPalette.primary : AppPalette.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected ? AppPalette.primary : AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppPalette.primary,
                        size: 18,
                      ),
                  ],
                ),
              ),
            );
          }

          return Container(
            padding: EdgeInsets.fromLTRB(
              18,
              12,
              18,
              18 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9DEE3),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Filter Ulang Tahun',
                    style: TextStyle(
                      color: AppPalette.ink,
                      fontSize: 18,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Cari pelanggan berdasarkan tanggal ulang tahun.',
                    style: TextStyle(color: AppPalette.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        selected: draftFilter == _BirthdayFilter.all,
                        onSelected: (_) => setSheetState(
                          () => draftFilter = _BirthdayFilter.all,
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Hari Ini'),
                        selected: draftFilter == _BirthdayFilter.today,
                        onSelected: (_) => setSheetState(
                          () => draftFilter = _BirthdayFilter.today,
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('3 Hari'),
                        selected: draftFilter == _BirthdayFilter.next3Days,
                        onSelected: (_) => setSheetState(
                          () => draftFilter = _BirthdayFilter.next3Days,
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('7 Hari'),
                        selected: draftFilter == _BirthdayFilter.next7Days,
                        onSelected: (_) => setSheetState(
                          () => draftFilter = _BirthdayFilter.next7Days,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  option(
                    _BirthdayFilter.date,
                    draftDate == null
                        ? 'Pilih tanggal tertentu'
                        : DateFormat(
                            'EEEE, d MMMM',
                            'id_ID',
                          ).format(draftDate!),
                    Icons.calendar_today_outlined,
                    selectDate,
                  ),
                  const SizedBox(height: 10),
                  option(
                    _BirthdayFilter.range,
                    draftRange == null
                        ? 'Pilih rentang tanggal'
                        : '${DateFormat('d MMM', 'id_ID').format(draftRange!.start)} – ${DateFormat('d MMM', 'id_ID').format(draftRange!.end)}',
                    Icons.date_range_outlined,
                    selectRange,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: () {
                        if (draftFilter == _BirthdayFilter.date &&
                            draftDate == null) {
                          selectDate();
                          return;
                        }
                        if (draftFilter == _BirthdayFilter.range &&
                            draftRange == null) {
                          selectRange();
                          return;
                        }
                        setState(() {
                          _birthdayFilter = draftFilter;
                          _birthdayDate = draftDate;
                          _birthdayRange = draftRange;
                        });
                        Navigator.pop(sheetContext);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPalette.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('TERAPKAN FILTER'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
