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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B2A41).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Rak Penyimpanan',
                  style: TextStyle(fontSize: 14, fontWeight: AppFont.w800),
                ),
                TextSpan(
                  text: ' (optional)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w400,
                    color: AppPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih lokasi rak tempat cucian disimpan.',
            style: TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
          const SizedBox(height: 12),
          _buildRakGrid(provider, selectedId),
        ],
      ),
    );
  }

  /// Rak ditata mengalir (Wrap) dengan jarak rapat, chip menyesuaikan lebar isinya.
  Widget _buildRakGrid(TransactionProvider provider, String? selectedId) {
    final options = <({String? id, String label, bool disabled, bool terisi})>[
      (id: null, label: 'Tanpa rak', disabled: false, terisi: false),
      for (final rak in _raks)
        (
          id: rak.id,
          label: rak.nama,
          disabled: rak.terisi && selectedId != rak.id,
          terisi: rak.terisi,
        ),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options) _rakChip(provider, option, selectedId),
      ],
    );
  }

  Widget _rakChip(
    TransactionProvider provider,
    ({String? id, String label, bool disabled, bool terisi}) option,
    String? selectedId,
  ) {
    final selected = selectedId == option.id;
    return ChoiceChip(
      // Area sentuh dibuat lebih besar agar mudah diklik.
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // Nama panjang turun ke baris kedua, tidak dipotong.
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (option.terisi) ...[
            const Icon(Icons.lock_rounded, size: 12),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(option.label, textAlign: TextAlign.center, maxLines: 2),
          ),
        ],
      ),
      selected: selected,
      showCheckmark: false,
      backgroundColor: const Color(0xFFF5F6F9),
      selectedColor: AppPalette.primary,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: AppFont.w700,
        color: selected ? Colors.white : AppPalette.ink,
      ),
      // Rak yang masih dipakai pesanan aktif tidak bisa dipilih.
      onSelected: option.disabled ? null : (_) => provider.setRakId(option.id),
    );
  }
}
