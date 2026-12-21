part of '../transaksi_screen.dart';

class _FilterSheet extends StatefulWidget {
  final _Filter initial;
  final bool dialog; // true: dialog tengah tanpa pilihan jenis tanggal
  const _FilterSheet({required this.initial, this.dialog = false});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late _DateType _type = widget.initial.type;
  late String _preset = widget.initial.preset;
  late DateTimeRange? _range = widget.initial.range;
  final _fmt = DateFormat('dd/MM/yyyy');

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _quick(String p) {
    final t = _today;
    setState(() {
      _preset = p;
      _range = switch (p) {
        'Hari Ini' => DateTimeRange(start: t, end: t),
        'Minggu Ini' => DateTimeRange(
          start: t.subtract(Duration(days: t.weekday - 1)),
          end: t,
        ),
        'Bulan Ini' => DateTimeRange(
          start: DateTime(t.year, t.month, 1),
          end: t,
        ),
        _ => null,
      };
    });
  }

  Future<void> _pick(bool start) async {
    final cur = _range ?? DateTimeRange(start: _today, end: _today);
    final d = await showDatePicker(
      context: context,
      initialDate: start ? cur.start : cur.end,
      firstDate: DateTime(2020),
      lastDate: _today,
    );
    if (d == null) return;
    setState(() {
      _preset = 'Rentang';
      var s = start ? d : cur.start;
      var e = start ? cur.end : d;
      if (e.isBefore(s)) start ? e = s : s = e;
      _range = DateTimeRange(start: s, end: e);
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget quick(String p) {
      final active = _preset == p;
      return Expanded(
        child: InkWell(
          onTap: () => _quick(p),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppPalette.primarySoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppPalette.primary : const Color(0xFFDDE2E8),
              ),
            ),
            child: Text(
              p,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? AppFont.w700 : AppFont.w500,
                color: active ? AppPalette.primary : AppPalette.ink,
              ),
            ),
          ),
        ),
      );
    }

    Widget dateField(String label, DateTime? v, bool start) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _pick(start),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFDDE2E8)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppPalette.muted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    v == null ? 'dd/mm/yyyy' : _fmt.format(v),
                    style: TextStyle(
                      fontSize: 13,
                      color: v == null ? AppPalette.muted : AppPalette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: widget.dialog
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, widget.dialog ? 6 : 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.dialog)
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
                      'Filter',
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
              if (!widget.dialog) ...[
                const Text(
                  'Jenis Tanggal',
                  style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<_DateType>(
                  initialValue: _type,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: _DateType.values
                      .map(
                        (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                      )
                      .toList(),
                  onChanged: (t) {
                    if (t == null) return;
                    // Jenis tanggal hanya berpengaruh jika ada rentang.
                    // Tanpa rentang (Semua), pilih Bulan Ini agar pilihan terasa.
                    setState(() => _type = t);
                    if (_range == null) _quick('Bulan Ini');
                  },
                ),
                const SizedBox(height: 16),
              ],
              const Text(
                'Pilihan Cepat',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  quick('Semua'),
                  const SizedBox(width: 8),
                  quick('Hari Ini'),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  quick('Minggu Ini'),
                  const SizedBox(width: 8),
                  quick('Bulan Ini'),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Pilih Rentang Tanggal',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  dateField('Tanggal Mulai', _range?.start, true),
                  const SizedBox(width: 12),
                  dateField('Tanggal Akhir', _range?.end, false),
                ],
              ),
              const SizedBox(height: 18),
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
                      onPressed: () => setState(() {
                        _type = _DateType.created;
                        _preset = 'Semua';
                        _range = null;
                      }),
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
                      onPressed: () {
                        if (_type != _DateType.created && _range == null) {
                          CustomToast.show(
                            context,
                            message:
                                'Pilih periode tanggal dulu agar filter ${_type.label} berfungsi.',
                            isError: true,
                          );
                          return;
                        }
                        Navigator.pop(
                          context,
                          _Filter(type: _type, range: _range, preset: _preset),
                        );
                      },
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
