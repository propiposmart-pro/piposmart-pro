part of 'ringkasan_screen.dart';

class _FilterSheet extends StatefulWidget {
  final _Preset preset;
  final DateTimeRange range;
  const _FilterSheet({required this.preset, required this.range});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late _Preset _preset = widget.preset;
  late DateTime _start = widget.range.start;
  late DateTime _end = widget.range.end;
  final _fmt = DateFormat('dd MMM yyyy', 'id_ID');

  void _choose(_Preset p) {
    final r = _presetRange(p);
    setState(() {
      _preset = p;
      _start = r.start;
      _end = r.end;
    });
  }

  Future<void> _pick(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(2020),
      lastDate: _todayDate(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: AppPalette.primary),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _preset = _Preset.custom;
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
        if (_start.isAfter(_end)) _start = _end;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final days = _end.difference(_start).inDays + 1;

    Widget quick(_Preset p) {
      final active = _preset == p;
      return Expanded(
        child: InkWell(
          onTap: () => _choose(p),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: active ? AppPalette.primarySoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppPalette.primary : const Color(0xFFDDE2E8),
                width: active ? 1.6 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (active) ...[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppPalette.primary,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  _presetLabel(p),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? AppFont.w700 : AppFont.w500,
                    color: active ? AppPalette.primary : AppPalette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget dateField(String label, DateTime value, bool isStart) {
      final active = _preset == _Preset.custom;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => _pick(isStart),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: active
                        ? AppPalette.primary
                        : const Color(0xFFDDE2E8),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 15,
                      color: active ? AppPalette.primary : AppPalette.muted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _fmt.format(value),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE2E8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(
                    child: Text(
                      'Filter Periode',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Text(
                'Pilihan Cepat',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  quick(_Preset.today),
                  const SizedBox(width: 8),
                  quick(_Preset.week),
                  const SizedBox(width: 8),
                  quick(_Preset.month),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Atau Pilih Rentang Tanggal',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  dateField('Tanggal Mulai', _start, true),
                  const SizedBox(width: 12),
                  dateField('Tanggal Akhir', _end, false),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppPalette.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_presetLabel(_preset)} · $days hari dipilih',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppPalette.ink,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _choose(_Preset.today),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPalette.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(
                        context,
                        _FilterResult(
                          _preset,
                          DateTimeRange(start: _start, end: _end),
                        ),
                      ),
                      child: const Text('Terapkan Filter'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
