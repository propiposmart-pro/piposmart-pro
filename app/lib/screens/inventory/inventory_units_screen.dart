import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';

/// Kelola Satuan: daftar satuan yang dipakai barang inventory.
/// Satuan diatur per barang (Edit barang); halaman ini merangkumnya.
class InventoryUnitsScreen extends StatelessWidget {
  const InventoryUnitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<InventoryProvider>().items;
    final counts = <String, int>{};
    for (final item in items) {
      for (final key in ['unit', 'usage_unit']) {
        final unit = item[key]?.toString().trim() ?? '';
        if (unit.isEmpty) continue;
        if (key == 'usage_unit' && unit == item['unit']) continue;
        counts.update(unit, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    final units = counts.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return Scaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppPalette.ink,
        ),
        title: const Text(
          'Kelola Satuan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
      ),
      body: units.isEmpty
          ? const Center(
              child: Text(
                'Belum ada satuan. Satuan dibuat saat menambah barang.',
                style: TextStyle(fontSize: 12.5, color: AppPalette.muted),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: units.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                if (i == units.length) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Satuan diatur per barang. Ubah lewat Edit barang di daftar Semua Stock.',
                      style: TextStyle(fontSize: 11.5, color: AppPalette.muted),
                    ),
                  );
                }
                final unit = units[i];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          unit,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: AppFont.w600,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      Text(
                        '${counts[unit]} barang',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
