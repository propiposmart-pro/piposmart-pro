import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class KeuntunganReceiptRow {
  final String label;
  final String value;
  final bool bold;
  const KeuntunganReceiptRow(this.label, this.value, {this.bold = false});
}

class KeuntunganReceiptSection {
  final String title;
  final List<KeuntunganReceiptRow> rows;
  final String? note;
  const KeuntunganReceiptSection(this.title, this.rows, {this.note});
}

/// Pratinjau struk laporan keuntungan dengan tata letak rapi (label kiri,
/// nilai kanan) dan dua aksi: cetak ke printer dan kirim ke WhatsApp.
class KeuntunganReceiptSheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final String periodLabel;
  final List<KeuntunganReceiptSection> sections;
  final VoidCallback onPrint;
  final VoidCallback onWhatsApp;

  /// Dipasang ke area struk (tanpa tombol) supaya bisa diambil sebagai gambar.
  final GlobalKey? captureKey;

  const KeuntunganReceiptSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.periodLabel,
    required this.sections,
    required this.onPrint,
    required this.onWhatsApp,
    this.captureKey,
  });

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: RepaintBoundary(
                key: captureKey,
                child: ColoredBox(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                    child: Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: AppFont.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: AppFont.w600,
                              color: AppPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            periodLabel,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppPalette.muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const SizedBox(height: 14),
                          for (final section in sections) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                section.title,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: AppFont.w800,
                                  letterSpacing: 0.6,
                                  color: AppPalette.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            for (final row in section.rows)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        row.label,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: row.bold
                                              ? AppFont.w800
                                              : AppFont.w500,
                                          color: row.bold
                                              ? AppPalette.ink
                                              : const Color(0xFF4B5563),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      row.value,
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: row.bold
                                            ? AppFont.w800
                                            : AppFont.w600,
                                        color: AppPalette.ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (section.note != null) ...[
                              const SizedBox(height: 2),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  section.note!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppPalette.muted,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            const Divider(height: 1, color: Color(0xFFEDEFF4)),
                            const SizedBox(height: 14),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPrint,
                  icon: const Icon(Icons.print_rounded, size: 18),
                  label: const Text('Cetak di Printer'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppPalette.ink,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: Color(0xFFDDE2E8)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onWhatsApp,
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('Kirim Ke Whatsapp'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
