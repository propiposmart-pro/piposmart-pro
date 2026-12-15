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
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEEF0F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rak Penyimpanan',
            style: TextStyle(fontSize: 14, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih lokasi rak tempat cucian disimpan.',
            style: TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Tanpa rak'),
                selected: selectedId == null,
                onSelected: (_) => provider.setRakId(null),
              ),
              for (final rak in _raks)
                ChoiceChip(
                  label: Text(rak.terisi ? '${rak.nama} (terisi)' : rak.nama),
                  selected: selectedId == rak.id,
                  // Rak yang masih dipakai pesanan aktif tidak bisa dipilih.
                  onSelected: rak.terisi && selectedId != rak.id
                      ? null
                      : (_) => provider.setRakId(rak.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
