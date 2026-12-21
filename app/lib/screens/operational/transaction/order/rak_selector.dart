import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:provider/provider.dart';

/// Pilihan rak penyimpanan untuk pesanan. Tampil hanya jika outlet punya rak aktif.
class RakSelector extends StatefulWidget {
  const RakSelector({super.key});

  @override
  State<RakSelector> createState() => _RakSelectorState();
}

class _RakOption {
  final String id;
  final String nama;
  final bool terisi;
  const _RakOption(this.id, this.nama, {this.terisi = false});
}

class _RakSelectorState extends State<RakSelector> {
  List<_RakOption> _raks = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.get('/raks', token: AuthStorage.token);
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['status'] == true) {
        final list = (body['data'] as List? ?? []);
        final raks = <_RakOption>[];
        for (final e in list) {
          final map = e as Map<String, dynamic>;
          if (map['status'] == 1) {
            raks.add(
              _RakOption(
                map['id'].toString(),
                map['nama'].toString(),
                terisi: map['terisi'] == true,
              ),
            );
          }
        }
        if (mounted) setState(() => _raks = raks);
      }
    } catch (_) {
      // Rak bersifat opsional: kalau gagal dimuat, bagian ini disembunyikan.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_raks.isEmpty) return const SizedBox.shrink();

    final provider = context.read<TransactionProvider>();
    final selectedId = context.select<TransactionProvider, String?>(
      (p) => p.selectedRakId,
    );
    final selectedLabel = selectedId == null
        ? 'Tanpa rak'
        : _raks
              .firstWhere(
                (r) => r.id == selectedId,
                orElse: () => const _RakOption('', 'Tanpa rak'),
              )
              .nama;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Rak Penyimpanan ',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
              TextSpan(
                text: '(opsional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w400,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _showRakSheet(provider, selectedId),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selectedLabel,
                    style: TextStyle(
                      color: selectedId == null ? Colors.grey : AppPalette.ink,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Pilihan rak dibuka di bottom sheet, seperti Pilih Parfum, supaya
  /// daftar rak yang banyak tidak memakan tempat di halaman pesanan.
  void _showRakSheet(TransactionProvider provider, String? selectedId) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final options = <({String? id, String label, bool terisi})>[
          (id: null, label: 'Tanpa rak', terisi: false),
          for (final rak in _raks)
            (id: rak.id, label: rak.nama, terisi: rak.terisi),
        ];
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFF8F9FA),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.only(top: 12, bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Icon(
                      Icons.inventory_2_rounded,
                      color: AppPalette.primary,
                      size: 24,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Pilih Rak Penyimpanan',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: AppFont.w800,
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      _buildRakOptionRow(
                        sheetContext,
                        provider,
                        option.id,
                        option.label,
                        option.terisi,
                        selectedId == option.id,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRakOptionRow(
    BuildContext sheetContext,
    TransactionProvider provider,
    String? id,
    String label,
    bool terisi,
    bool isSelected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () {
          provider.setRakId(id);
          Navigator.pop(sheetContext);
        },
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppPalette.ink : Colors.grey.shade400,
              width: isSelected ? 2 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSelected ? AppPalette.ink : const Color(0xFFE3E7ED),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  id == null ? Icons.block_rounded : Icons.inventory_2_rounded,
                  color: isSelected ? Colors.white : AppPalette.ink,
                  size: 18,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                    if (terisi)
                      const Text(
                        'Sedang terisi',
                        style: TextStyle(fontSize: 12, color: AppPalette.muted),
                      ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppPalette.ink,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
