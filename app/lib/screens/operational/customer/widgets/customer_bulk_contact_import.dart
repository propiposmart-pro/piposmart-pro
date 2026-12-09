part of '../customer_list_screen.dart';

class _BulkContactCandidate {
  final String name;
  final String phone;
  final String gender;

  const _BulkContactCandidate({
    required this.name,
    required this.phone,
    this.gender = '',
  });

  Map<String, dynamic> toPayload() => {
    'nama': name,
    'no_hp': phone,
    'alamat': '',
    'jenis_kelamin': gender,
  };

  _BulkContactCandidate copyWith({
    String? name,
    String? phone,
    String? gender,
  }) {
    return _BulkContactCandidate(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
    );
  }
}

class _BulkContactPickerScreen extends StatefulWidget {
  final List<Contact> contacts;

  const _BulkContactPickerScreen({required this.contacts});

  @override
  State<_BulkContactPickerScreen> createState() =>
      _BulkContactPickerScreenState();
}

class _BulkContactPickerScreenState extends State<_BulkContactPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _selectedIndexes = <int>{};
  String _query = '';

  List<_BulkContactCandidate> get _candidates {
    final items = <_BulkContactCandidate>[];
    for (final contact in widget.contacts) {
      final name = sanitizeCustomerName(contact.displayName ?? '');
      final phone = pickContactPhoneNumber(contact.phones);
      if (name.isEmpty && phone.isEmpty) continue;
      items.add(
        _BulkContactCandidate(
          name: name.isEmpty ? 'Tanpa Nama' : name,
          phone: phone,
        ),
      );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    final filtered = candidates.asMap().entries.where((entry) {
      final item = entry.value;
      final query = _query.toLowerCase();
      return query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.phone.contains(query);
    }).toList();

    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Pilih Kontak',
          style: TextStyle(color: Colors.black, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 15),
            child: Column(
              children: [
                AppSearchField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  hintText: "Cari kontak",
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _SummaryBadge(
                      label: 'Total',
                      value: '${filtered.length}',
                      color: Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    _SummaryBadge(
                      label: 'Terpilih',
                      value: '${_selectedIndexes.length}',
                      color: AppPalette.primary,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: filtered.isEmpty
                          ? null
                          : () {
                              final selectable = filtered
                                  .where(
                                    (entry) => entry.value.phone.isNotEmpty,
                                  )
                                  .map((entry) => entry.key)
                                  .toSet();
                              setState(() {
                                final allSelected =
                                    selectable.isNotEmpty &&
                                    selectable.every(_selectedIndexes.contains);
                                if (allSelected) {
                                  _selectedIndexes.removeAll(selectable);
                                } else {
                                  _selectedIndexes.addAll(selectable);
                                }
                              });
                            },
                      icon: Icon(
                        filtered
                                .where((entry) => entry.value.phone.isNotEmpty)
                                .map((entry) => entry.key)
                                .every(_selectedIndexes.contains)
                            ? Icons.deselect_rounded
                            : Icons.select_all_rounded,
                        size: 18,
                      ),
                      label: Text(
                        filtered
                                .where((entry) => entry.value.phone.isNotEmpty)
                                .map((entry) => entry.key)
                                .every(_selectedIndexes.contains)
                            ? 'Batalkan Semua'
                            : 'Pilih Semua',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              itemBuilder: (context, index) {
                final entry = filtered[index];
                final actualIndex = entry.key;
                final item = entry.value;
                final selected = _selectedIndexes.contains(actualIndex);
                final hasPhone = item.phone.isNotEmpty;
                return Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: hasPhone
                        ? () {
                            setState(() {
                              if (selected) {
                                _selectedIndexes.remove(actualIndex);
                              } else {
                                _selectedIndexes.add(actualIndex);
                              }
                            });
                          }
                        : null,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? AppPalette.primary
                              : Colors.grey.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppPalette.primary
                                  : AppPalette.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              selected
                                  ? Icons.check_rounded
                                  : Icons.person_rounded,
                              color: selected
                                  ? Colors.white
                                  : AppPalette.primary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: AppFont.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  hasPhone
                                      ? formatPhoneForDisplay(item.phone)
                                      : 'Tidak ada nomor',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: hasPhone
                                        ? Colors.grey.shade600
                                        : Colors.redAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemCount: filtered.length,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _selectedIndexes.isEmpty
                  ? null
                  : () {
                      final selectedItems = _selectedIndexes
                          .map((index) => candidates[index])
                          .toList();
                      Navigator.pop(context, selectedItems);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                "LANJUTKAN (${_selectedIndexes.length})",
                style: const TextStyle(letterSpacing: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String formatPhoneForDisplay(String phone) {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    return cleanPhone
        .replaceAllMapped(RegExp(r'.{4}'), (match) => '${match.group(0)}-')
        .replaceAll(RegExp(r'-$'), '');
  }
}

class _BulkCustomerImportReviewScreen extends StatefulWidget {
  final List<_BulkContactCandidate> items;

  const _BulkCustomerImportReviewScreen({required this.items});

  @override
  State<_BulkCustomerImportReviewScreen> createState() =>
      _BulkCustomerImportReviewScreenState();
}

class _BulkCustomerImportReviewScreenState
    extends State<_BulkCustomerImportReviewScreen> {
  late List<_BulkContactCandidate> _items;
  bool _submitting = false;

  ({Set<int> invalidIndexes, int validCount, int invalidCount}) _reviewState() {
    final seenPhones = <String>{};
    final invalidIndexes = <int>{};
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (item.name.trim().isEmpty || item.phone.trim().isEmpty) {
        invalidIndexes.add(i);
        continue;
      }
      if (!seenPhones.add(item.phone.trim())) {
        invalidIndexes.add(i);
      }
    }
    return (
      invalidIndexes: invalidIndexes,
      validCount: _items.length - invalidIndexes.length,
      invalidCount: invalidIndexes.length,
    );
  }

  @override
  void initState() {
    super.initState();
    _items = List<_BulkContactCandidate>.from(widget.items);
  }

  @override
  Widget build(BuildContext context) {
    final review = _reviewState();
    final invalidIndexes = review.invalidIndexes;

    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Review Import',
          style: TextStyle(color: Colors.black, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              itemBuilder: (context, index) {
                final item = _items[index];
                final invalid = invalidIndexes.contains(index);
                return Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      final updated = await _showBulkContactEditor(
                        context,
                        item,
                      );
                      if (updated == null || !mounted) return;
                      setState(() {
                        _items[index] = updated;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: invalid
                              ? Colors.redAccent.withValues(alpha: 0.3)
                              : Colors.grey.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: AppFont.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.edit_rounded,
                                size: 16,
                                color: AppPalette.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.phone.isEmpty
                                ? 'Tidak ada nomor WhatsApp'
                                : item.phone,
                            style: TextStyle(
                              fontSize: 12,
                              color: item.phone.isEmpty
                                  ? Colors.redAccent
                                  : Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.gender.isEmpty
                                ? 'Gender: Netral / belum diisi'
                                : 'Gender: ${item.gender == 'P' ? 'Wanita' : 'Pria'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          if (invalid) ...[
                            const SizedBox(height: 8),
                            Text(
                              item.phone.isEmpty
                                  ? 'Nomor WhatsApp kosong'
                                  : 'Nomor duplikat di daftar import ini',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.redAccent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemCount: _items.length,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _submitting
                  ? null
                  : () async {
                      final payload = <Map<String, dynamic>>[];
                      final localSeen = <String>{};
                      for (final item in _items) {
                        if (item.name.trim().isEmpty ||
                            item.phone.trim().isEmpty) {
                          continue;
                        }
                        if (!localSeen.add(item.phone.trim())) {
                          continue;
                        }
                        payload.add(item.toPayload());
                      }

                      if (payload.isEmpty) {
                        CustomToast.show(
                          context,
                          message: "Tidak ada kontak valid untuk diimport",
                          isError: true,
                        );
                        return;
                      }

                      setState(() => _submitting = true);
                      final res = await context
                          .read<CustomerProvider>()
                          .importCustomersBulk(payload);
                      if (!context.mounted) return;
                      setState(() => _submitting = false);

                      if (!(res['success'] == true)) {
                        CustomToast.show(
                          context,
                          message:
                              res['message']?.toString() ??
                              'Gagal import pelanggan',
                          isError: true,
                        );
                        return;
                      }

                      final data = Map<String, dynamic>.from(
                        (res['data'] as Map?)?.cast<String, dynamic>() ??
                            const {},
                      );
                      final successCount = data['success_count'] ?? 0;
                      final skippedCount = data['skipped_count'] ?? 0;
                      final failedCount = data['failed_count'] ?? 0;
                      final rawResults = (data['results'] as List? ?? const [])
                          .cast<dynamic>()
                          .map((item) => Map<String, dynamic>.from(item as Map))
                          .toList();

                      if (!context.mounted) return;
                      await showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (sheetContext) => _ImportResultSheet(
                          successCount: successCount,
                          skippedCount: skippedCount,
                          failedCount: failedCount,
                          results: rawResults,
                        ),
                      );
                      if (!context.mounted) return;
                      Navigator.pop(context, true);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      "IMPORT ${_items.length} KONTAK",
                      style: const TextStyle(letterSpacing: 0.4),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Future<_BulkContactCandidate?> _showBulkContactEditor(
    BuildContext context,
    _BulkContactCandidate item,
  ) {
    final nameController = TextEditingController(text: item.name);
    final phoneController = TextEditingController(text: item.phone);
    String selectedGender = item.gender;

    return showModalBottomSheet<_BulkContactCandidate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final bottomSafe = MediaQuery.of(sheetContext).viewPadding.bottom;
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + bottomSafe),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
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
                        'Edit Kontak Import',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: nameController,
                        labelText: 'Nama Lengkap',
                        hintText: 'Nama pelanggan',
                        fillColor: const Color(0xFFF9F9F9),
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: phoneController,
                        labelText: 'Nomor WhatsApp',
                        hintText: '08123456789',
                        keyboardType: TextInputType.phone,
                        fillColor: const Color(0xFFF9F9F9),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Jenis Kelamin',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildEditorGenderChip(
                            label: 'Netral',
                            value: '',
                            selectedGender: selectedGender,
                            onSelected: (value) {
                              setSheetState(() => selectedGender = value);
                            },
                          ),
                          const SizedBox(width: 10),
                          _buildEditorGenderChip(
                            label: 'Pria',
                            value: 'L',
                            selectedGender: selectedGender,
                            onSelected: (value) {
                              setSheetState(() => selectedGender = value);
                            },
                          ),
                          const SizedBox(width: 10),
                          _buildEditorGenderChip(
                            label: 'Wanita',
                            value: 'P',
                            selectedGender: selectedGender,
                            onSelected: (value) {
                              setSheetState(() => selectedGender = value);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                              item.copyWith(
                                name: sanitizeCustomerName(
                                  nameController.text,
                                  fallback: 'Tanpa Nama',
                                ),
                                phone: normalizeContactPhone(
                                  phoneController.text,
                                ),
                                gender: selectedGender,
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppPalette.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: const Text('SIMPAN PERUBAHAN'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEditorGenderChip({
    required String label,
    required String value,
    required String selectedGender,
    required ValueChanged<String> onSelected,
  }) {
    final selected = selectedGender == value;
    return Expanded(
      child: InkWell(
        onTap: () => onSelected(value),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? AppPalette.primary
                : AppPalette.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppPalette.primary
                  : AppPalette.primary.withValues(alpha: 0.18),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w600,
                color: selected ? Colors.white : AppPalette.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryBadge extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 12, color: color, fontFamily: 'Inter'),
          children: [
            TextSpan(
              text: '$value ',
              style: const TextStyle(fontWeight: AppFont.w700),
            ),
            TextSpan(text: label),
          ],
        ),
      ),
    );
  }
}
