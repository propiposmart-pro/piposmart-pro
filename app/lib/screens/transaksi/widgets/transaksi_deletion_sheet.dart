import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

/// Riwayat transaksi yang dihapus. Hanya membaca catatan penghapusan;
/// tidak mengubah laporan.
Future<void> showTransaksiDeletionSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _TransaksiDeletionSheet(),
  );
}

class _TransaksiDeletionSheet extends StatefulWidget {
  const _TransaksiDeletionSheet();

  @override
  State<_TransaksiDeletionSheet> createState() =>
      _TransaksiDeletionSheetState();
}

class _TransaksiDeletionSheetState extends State<_TransaksiDeletionSheet> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.get(
        ApiEndpoints.transaksiDeletions,
        token: AuthStorage.token,
      );
      final body = jsonDecode(res.body);
      final data = body is Map ? body['data'] : null;
      final list = data is List ? data : const [];
      if (!mounted) return;
      setState(() {
        _items = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat riwayat hapus.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.75;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Riwayat Transaksi Dihapus',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: TextButton(onPressed: _load, child: Text(_error!)),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(
          'Belum ada transaksi yang dihapus.',
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _DeletionCard(item: _items[i]),
    );
  }
}

class _DeletionCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _DeletionCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse('${item['created_at'] ?? ''}')?.toLocal();
    final when = created == null
        ? '-'
        : DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(created);
    final total = (item['total'] as num?)?.toDouble() ?? 0;
    final reason = '${item['reason'] ?? ''}'.trim();
    final deletedBy = '${item['deleted_by'] ?? ''}'.trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${item['invoice'] ?? '-'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                CurrencyFormatter.formatToRupiah(total),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppPalette.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${item['customer_name'] ?? 'Tanpa Nama'}',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          if (reason.isNotEmpty)
            Text('Alasan: $reason', style: const TextStyle(fontSize: 12)),
          Text(
            'Dihapus oleh ${deletedBy.isEmpty ? '-' : deletedBy} • $when',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
