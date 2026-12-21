import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';

/// Daftar pelanggan yang belum bertransaksi pada periode terpilih, untuk
/// bahan follow-up owner agar pelanggan datang lagi.
class InactiveCustomerTab extends StatefulWidget {
  final String startDate;
  final String endDate;

  const InactiveCustomerTab({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<InactiveCustomerTab> createState() => _InactiveCustomerTabState();
}

class _InactiveCustomerTabState extends State<InactiveCustomerTab> {
  Future<List<Map<String, dynamic>>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant InactiveCustomerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startDate != widget.startDate ||
        oldWidget.endDate != widget.endDate) {
      setState(() => _future = _load());
    }
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final token = context.read<AuthProvider>().token ?? '';
    final url = Uri(
      path: ApiEndpoints.customerInactive,
      queryParameters: {
        'start_date': widget.startDate,
        'end_date': widget.endDate,
      },
    ).toString();
    final response = await ApiClient.get(url, token: token);
    if (response.statusCode != 200) {
      throw Exception(response.statusCode);
    }
    final data = jsonDecode(response.body)['data'] as Map<String, dynamic>;
    return ((data['rows'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  String _lastLabel(String? raw) {
    if (raw == null || raw.isEmpty) return 'Belum pernah transaksi';
    final parts = raw.split('-');
    if (parts.length != 3) return raw;
    return 'Terakhir ${parts[2]}/${parts[1]}/${parts[0]}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('Daftar gagal dimuat')),
          );
        }
        final rows = snapshot.data ?? const [];
        if (rows.isEmpty) {
          return const EmptyStateWidget(
            message: 'Semua pelanggan sudah bertransaksi pada periode ini',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${rows.length} pelanggan belum datang pada periode ini',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 10),
            for (final r in rows)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF1E7E3)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${r['nama'] ?? '-'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: AppFont.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${(r['no_hp'] ?? '').toString().isEmpty ? '-' : r['no_hp']}'
                            ' · ${_lastLabel(r['last_transaksi']?.toString())}',
                            maxLines: 2,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
