import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

/// Helper tampilan form outlet: pemilih lokasi, pilihan bertombol,
/// kolom isian, kartu bagian, dan pemilih dari bottom sheet.
/// Semuanya tidak memegang state sendiri, jadi dipisah dari layar utama.
mixin OutletFormBuilders<W extends StatefulWidget> on State<W> {
  void showLocationPicker({
    required String title,
    required List<dynamic> items,
    required String? selectedCode,
    required Function(String code) onSelected,
    bool isLoading = false,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.mediumImpact();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(35)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 15),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 25),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                ),
                Expanded(
                  child: isLoading
                      ? const Center(
                          child: AppCircularLoader(color: AppPalette.primary),
                        )
                      : items.isEmpty
                      ? const Center(child: Text("Data tidak tersedia"))
                      : ListView.builder(
                          itemCount: items.length,
                          padding: const EdgeInsets.only(bottom: 50),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final isSelected =
                                item['code'].toString() == selectedCode;
                            return InkWell(
                              onTap: () {
                                onSelected(item['code'].toString());
                                Navigator.pop(context);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 25,
                                  vertical: 18,
                                ),
                                color: isSelected
                                    ? AppPalette.primary.withValues(alpha: 0.05)
                                    : Colors.transparent,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item['name'],
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: isSelected
                                              ? AppPalette.primary
                                              : const Color(0xFF2C3E50),
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppPalette.primary,
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- ACTION SIMPAN ---

  Widget buildBottomSheetSelector<V>({
    required V? value,
    required String hint,
    required List<V> options,
    required String Function(V value) itemLabel,
    required ValueChanged<V> onSelected,
    String? displayText,
  }) {
    return InkWell(
      onTap: () => showBottomSheetSelector<V>(
        title: hint,
        value: value,
        options: options,
        itemLabel: itemLabel,
        onSelected: onSelected,
      ),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE6EAF0)),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.025),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                displayText ?? hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: displayText != null
                      ? const Color(0xFF2C3E50)
                      : const Color(0xFFB6C0CC),
                  fontSize: 13,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }

  void showBottomSheetSelector<V>({
    required String title,
    required V? value,
    required List<V> options,
    required String Function(V value) itemLabel,
    required ValueChanged<V> onSelected,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.mediumImpact();

    showModalBottomSheet<V>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5EAF0),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        Text(
                          'Pilih salah satu',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: title.toLowerCase() == 'bulan'
                        ? GridView.builder(
                            shrinkWrap: true,
                            padding: EdgeInsets.fromLTRB(
                              12,
                              0,
                              12,
                              24 + MediaQuery.of(sheetContext).padding.bottom,
                            ),
                            itemCount: options.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  mainAxisExtent: 46,
                                ),
                            itemBuilder: (context, index) {
                              final item = options[index];
                              final selected = value != null && item == value;
                              return InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onSelected(item);
                                  Navigator.pop(sheetContext);
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppPalette.primary.withValues(
                                            alpha: 0.08,
                                          )
                                        : const Color(0xFFF9FAFB),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? AppPalette.primary
                                          : const Color(0xFFE8EDF2),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          itemLabel(item),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: selected
                                                ? AppPalette.primary
                                                : const Color(0xFF2C3E50),
                                          ),
                                        ),
                                      ),
                                      if (selected)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 17,
                                          color: AppPalette.primary,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: EdgeInsets.fromLTRB(
                              12,
                              0,
                              12,
                              24 + MediaQuery.of(sheetContext).padding.bottom,
                            ),
                            itemCount: options.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final item = options[index];
                              final selected = value != null && item == value;
                              return InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onSelected(item);
                                  Navigator.pop(sheetContext);
                                },
                                borderRadius: BorderRadius.circular(18),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppPalette.primary.withValues(
                                            alpha: 0.08,
                                          )
                                        : const Color(0xFFF9FAFB),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: selected
                                          ? AppPalette.primary
                                          : const Color(0xFFE8EDF2),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          itemLabel(item),
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: selected
                                                ? AppPalette.primary
                                                : const Color(0xFF2C3E50),
                                          ),
                                        ),
                                      ),
                                      if (selected)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: AppPalette.primary,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget buildOptionGroup({
    required String title,
    required String helper,
    required List<String> options,
    required String? selectedValue,
    required ValueChanged<String> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2C3E50),
              ),
            ),
            const SizedBox(width: 4),
            const Text(
              '*',
              style: TextStyle(color: AppPalette.primary, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          helper,
          style: const TextStyle(
            color: Color(0xFF9CA3AF),
            fontSize: 12,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        for (final option in options) ...[
          _optionTile(
            label: option,
            selected: selectedValue == option,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelected(option);
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _optionTile({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? AppPalette.primaryPale : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppPalette.primary : const Color(0xFFE5E7EB),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppPalette.primary
                        : const Color(0xFF111827),
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? AppPalette.primary
                        : const Color(0xFFD1D5DB),
                    width: selected ? 6 : 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget modernField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2),
          child: Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '*',
                style: TextStyle(color: AppPalette.primary, fontSize: 13),
              ),
            ],
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFB0B7C3), fontSize: 14),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppPalette.primary,
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Bagian isian: nomor langkah, judul, lalu isinya tanpa kartu berbayang.
  Widget sectionCard({
    int? step,
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppPalette.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${step ?? ''}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    );
  }

  Widget buildLabel(String text, {bool isRequired = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4),
    child: Row(
      children: [
        if (isRequired)
          const Text(
            '*',
            style: TextStyle(color: AppPalette.primary, fontSize: 14),
          ),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: Color(0xFF2C3E50)),
        ),
      ],
    ),
  );

  Widget buildSelectorTrigger({
    required String label,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: label == "Pilih"
                      ? Colors.grey
                      : const Color(0xFF2C3E50),
                ),
              ),
            ),
            isLoading
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: AppCircularLoader(
                      strokeWidth: 2,
                      color: AppPalette.primary,
                    ),
                  )
                : const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 24,
                    color: Color(0xFF2C3E50),
                  ),
          ],
        ),
      ),
    );
  }
}
