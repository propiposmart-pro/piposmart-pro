part of 'employee_form_screen.dart';

class SalarySettingsScreenEmbedded extends StatefulWidget {
  final Map<String, dynamic>? initialConfig;

  const SalarySettingsScreenEmbedded({super.key, this.initialConfig});

  @override
  State<SalarySettingsScreenEmbedded> createState() =>
      SalarySettingsScreenEmbeddedState();
}

class SalarySettingsScreenEmbeddedState
    extends State<SalarySettingsScreenEmbedded> {
  static const List<String> _weekDays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  static const List<String> _monthlySchedules = ['Setiap Tanggal'];
  // Mingguan hanya boleh dibayar seminggu sekali (di hari tertentu).
  static const List<String> _weeklySchedules = ['Setiap Minggu'];
  static const List<String> _dailySchedules = [
    'Setiap Hari',
    'Setiap Beberapa Hari',
  ];
  static const List<String> _intervalOptions = [
    '3 Hari Sekali',
    '7 Hari Sekali',
    '14 Hari Sekali',
  ];

  final _amountController = TextEditingController();
  final _monthlyDayController = TextEditingController(text: '25');
  final _everyDaysController = TextEditingController(text: '3');

  String _salaryType = 'Bulanan';
  String _salarySchedule = 'Setiap Tanggal';
  String _weeklyDay = 'Senin';
  bool _prefilled = false;

  @override
  void dispose() {
    _amountController.dispose();
    _monthlyDayController.dispose();
    _everyDaysController.dispose();
    super.dispose();
  }

  List<String> get _activeScheduleOptions {
    switch (_salaryType) {
      case 'Mingguan':
        return _weeklySchedules;
      case 'Harian':
        return _dailySchedules;
      default:
        return _monthlySchedules;
    }
  }

  String get _nominalLabel {
    switch (_salaryType) {
      case 'Mingguan':
        return 'Upah Per Minggu';
      case 'Harian':
        return 'Upah Per Hari';
      default:
        return 'Nominal';
    }
  }

  String get _scheduleLabel {
    switch (_salaryType) {
      case 'Harian':
        return 'Jadwal Pembayaran';
      default:
        return 'Tanggal Gajian';
    }
  }

  void _updateSalaryType(String value) {
    setState(() {
      _salaryType = value;
      _salarySchedule = _activeScheduleOptions.first;
      if (_salaryType == 'Bulanan' &&
          _monthlyDayController.text.trim().isEmpty) {
        _monthlyDayController.text = '25';
      } else if (_salaryType == 'Mingguan' && _weeklyDay.trim().isEmpty) {
        _weeklyDay = 'Senin';
      } else if (_salaryType == 'Harian' &&
          _everyDaysController.text.trim().isEmpty) {
        _everyDaysController.text = '3';
      }
    });
  }

  void _updateSchedule(String value) {
    setState(() {
      _salarySchedule = value;
      if (_salaryType == 'Harian' && value == 'Setiap Hari') {
        _everyDaysController.text = '1';
      } else if (value == 'Setiap Beberapa Hari' &&
          _everyDaysController.text.trim().isEmpty) {
        _everyDaysController.text = '3';
      }
    });
  }

  double get _amountValue =>
      CurrencyFormatter.parseRupiahToDouble(_amountController.text);

  int? _parseIntField(String value) {
    final parsed = int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), ''));
    return parsed == null || parsed <= 0 ? null : parsed;
  }

  String? validateCurrentDraft() {
    if (_amountValue <= 0) {
      return 'Nominal gaji wajib diisi';
    }
    if (_amountValue > 999999999) {
      return 'Nominal gaji maksimal Rp999.999.999';
    }

    if (_salaryType == 'Bulanan') {
      final day = _parseIntField(_monthlyDayController.text);
      if (day == null || day < 1 || day > 31) {
        return 'Tanggal gajian bulanan harus antara 1 sampai 31';
      }
    } else if (_salaryType == 'Mingguan') {
      if (_weeklyDay.isEmpty) {
        return 'Pilih hari pembayaran';
      }
    } else {
      if (_salarySchedule == 'Setiap Beberapa Hari') {
        final days = _parseIntField(_everyDaysController.text);
        if (days == null) {
          return 'Isi jumlah hari pembayaran';
        }
      }
    }

    return null;
  }

  Map<String, dynamic>? currentPayload() {
    final validationError = validateCurrentDraft();
    if (validationError != null) return null;

    final amount = _amountValue;
    final salaryType = switch (_salaryType) {
      'Mingguan' => 'weekly',
      'Harian' => 'daily',
      _ => 'monthly',
    };

    final payload = <String, dynamic>{
      'salary_type': salaryType,
      'amount': amount,
      'is_active': true,
    };

    if (_salaryType == 'Bulanan') {
      payload['schedule_type'] = 'fixed_date';
      payload['pay_day'] = _parseIntField(_monthlyDayController.text);
    } else if (_salaryType == 'Mingguan') {
      // Mingguan selalu dibayar seminggu sekali di hari tertentu.
      payload['schedule_type'] = 'every_week';
      payload['pay_day_name'] = _weeklyDay;
    } else {
      if (_salarySchedule == 'Setiap Hari') {
        payload['schedule_type'] = 'daily';
      } else {
        payload['schedule_type'] = 'every_n_days';
        payload['pay_every_days'] = _parseIntField(_everyDaysController.text);
      }
    }

    return payload;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _applyPrefill();
  }

  void _applyPrefill() {
    if (_prefilled) return;
    final config = widget.initialConfig;
    if (config == null) return;

    _salaryType = _salaryTypeFromConfig(config);
    _salarySchedule = _scheduleLabelFromConfig(config);
    _amountController.text = _formatAmountText(config);
    _monthlyDayController.text = _payDayText(config);
    _everyDaysController.text = _payEveryDaysText(config);
    _weeklyDay = _payDayNameText(config);
    // Pastikan schedule valid untuk tipe gaji ini. Config lama Mingguan yang
    // tersimpan 'tiap N hari' opsinya sudah dihapus → fallback ke opsi pertama
    // agar dropdown tidak error (value di luar items).
    if (!_activeScheduleOptions.contains(_salarySchedule)) {
      _salarySchedule = _activeScheduleOptions.first;
    }
    _prefilled = true;
  }

  String _salaryTypeFromConfig(Map<String, dynamic>? config) {
    final raw = config?['salary_type']?.toString().toLowerCase();
    switch (raw) {
      case 'weekly':
      case 'mingguan':
        return 'Mingguan';
      case 'daily':
      case 'harian':
        return 'Harian';
      case 'monthly':
      case 'bulanan':
        return 'Bulanan';
      default:
        return 'Bulanan';
    }
  }

  String _scheduleLabelFromConfig(Map<String, dynamic>? config) {
    final raw = config?['schedule_type']?.toString();
    if (raw == 'every_week') return 'Setiap Minggu';
    if (raw == 'daily' || raw == 'harian') return 'Setiap Hari';
    if (raw == 'every_n_days') {
      final amount = _parseIntField(
        config?['pay_every_days']?.toString() ?? '',
      );
      return (amount ?? 3) <= 1 ? 'Setiap Hari' : 'Setiap Beberapa Hari';
    }
    return 'Setiap Tanggal';
  }

  String _formatAmountText(Map<String, dynamic>? config) {
    final value = config?['amount'];
    if (value == null) return '';
    return CurrencyFormatter.formatNumberToInput(value);
  }

  String _payDayText(Map<String, dynamic>? config) {
    final value = config?['pay_day'];
    return value?.toString() ?? '25';
  }

  String _payEveryDaysText(Map<String, dynamic>? config) {
    final value = config?['pay_every_days'];
    return value?.toString() ?? '3';
  }

  String _payDayNameText(Map<String, dynamic>? config) {
    return config?['pay_day_name']?.toString() ?? 'Senin';
  }

  @override
  Widget build(BuildContext context) {
    final showMonthlyDate = _salaryType == 'Bulanan';
    final showDailyInterval =
        _salaryType == 'Harian' && _salarySchedule == 'Setiap Beberapa Hari';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppPalette.primary, AppPalette.primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.payments_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Pengaturan Gaji",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Isi nominal dan jadwal pembayaran karyawan.",
                      style: TextStyle(
                        color: Color(0xFFFFE7DD),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _salaryField(
          title: 'Tipe Gaji',
          child: SalaryChipSelect(
            value: _salaryType,
            options: const [
              SalaryChipOption('Bulanan', 'Bulanan'),
              SalaryChipOption('Mingguan', 'Mingguan'),
              SalaryChipOption('Harian', 'Harian'),
            ],
            onChanged: _updateSalaryType,
          ),
        ),
        const SizedBox(height: 14),
        _salaryField(
          title: _nominalLabel,
          child: SalaryAmountField(
            controller: _amountController,
            hintText: _salaryType == 'Harian' ? 'Rp 50.000' : 'Rp 350.000',
          ),
        ),
        const SizedBox(height: 14),
        if (showMonthlyDate) ...[
          _salaryField(
            title: _scheduleLabel,
            child: SalaryDateSelectField(
              valueText: _monthlyDayController.text.isNotEmpty
                  ? 'Tanggal ${_monthlyDayController.text}'
                  : 'Tanggal 25',
              onTap: _pickTanggalGajian,
            ),
          ),
        ] else if (_salaryType == 'Mingguan') ...[
          // Mingguan otomatis dibayar sekali seminggu → cukup pilih hari.
          _salaryField(
            title: 'Hari Pembayaran',
            child: SalarySelectField<String>(
              value: _weeklyDay,
              options: _weekDays.map((d) => SalarySelectOption(d, d)).toList(),
              onChanged: (val) => setState(() => _weeklyDay = val),
            ),
          ),
        ] else ...[
          _salaryField(
            title: _scheduleLabel,
            child: SalaryChipSelect(
              value: _salarySchedule,
              options: const [
                SalaryChipOption('Setiap Hari', 'Setiap Hari'),
                SalaryChipOption(
                  'Setiap Beberapa Hari',
                  'Setiap Beberapa Hari',
                ),
              ],
              onChanged: _updateSchedule,
            ),
          ),
          if (showDailyInterval) ...[
            const SizedBox(height: 14),
            _salaryField(
              title: 'Bayar Setiap',
              child: SalaryChipSelect(
                // Guard: nilai lama di luar opsi (mis. 5) → fallback ke 3.
                value:
                    _intervalOptions.contains(
                      '${_parseIntField(_everyDaysController.text) ?? 3} Hari Sekali',
                    )
                    ? '${_parseIntField(_everyDaysController.text) ?? 3} Hari Sekali'
                    : '3 Hari Sekali',
                options: _intervalOptions
                    .map((o) => SalaryChipOption(o, o))
                    .toList(),
                onChanged: (val) {
                  final days = val.split(' ').first;
                  setState(() => _everyDaysController.text = days);
                },
              ),
            ),
          ],
        ],
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE6EAF2)),
          ),
          child: const Text(
            "Pengaturan ini dipakai untuk membuat payroll otomatis. Kalau belum mau diisi sekarang, nanti bisa diatur dari menu Penggajian.",
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: Color(0xFF667085),
            ),
          ),
        ),
      ],
    );
  }

  Widget _salaryField({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [SalaryFieldLabel(title), const SizedBox(height: 8), child],
    );
  }

  Future<void> _pickTanggalGajian() async {
    final currentDay = (_parseIntField(_monthlyDayController.text) ?? 25).clamp(
      1,
      31,
    );
    final picked = await showDayOfMonthPicker(
      context: context,
      selectedDay: currentDay,
    );
    if (picked != null && mounted) {
      setState(() => _monthlyDayController.text = '$picked');
    }
  }
}
