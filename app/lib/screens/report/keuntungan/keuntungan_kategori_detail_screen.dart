import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/report/pengeluaran/pengeluaran_detail_page.dart';
import 'package:piposmart_pro/shared/widgets/app_page_bar.dart';

/// Daftar pengeluaran satu kategori pada periode laporan keuntungan.
/// Tap item membuka detail pengeluaran yang sama dengan Laporan Pengeluaran.
class KeuntunganKategoriDetailScreen extends StatefulWidget {
  final String token;
  final String start;
  final String end;
  final String kategoriId;
  final String kategoriNama;

  const KeuntunganKategoriDetailScreen({
    super.key,
    required this.token,
    required this.start,
    required this.end,
    required this.kategoriId,
    required this.kategoriNama,
  });

  @override
  State<KeuntunganKategoriDetailScreen> createState() =>
      _KeuntunganKategoriDetailScreenState();
}

class _KeuntunganKategoriDetailScreenState
    extends State<KeuntunganKategoriDetailScreen> {
  static final NumberFormat _rp = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final DateFormat _tgl = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

  bool _loading = true;
  String? _error;
  List<ExpenseDetail> _items = const [];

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
      final url = Uri.parse(ApiEndpoints.reportProfitLossDetailExpense)
          .replace(
            queryParameters: {
              'start_date': widget.start,
              'end_date': widget.end,
              'kategori_id': widget.kategoriId,
            },
          )
          .toString();
      final response = await ApiClient.get(url, token: widget.token);
      final body = jsonDecode(response.body);
      if (response.statusCode != 200 || body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal memuat pengeluaran');
      }
      final detail = body['data']?['detail_pengeluaran'];
      final raw = detail is Map ? detail['data'] : detail;
      final list = raw is List ? raw : const [];
      if (!mounted) return;
      setState(() {
        _items = [
          for (final e in list)
            if (e is Map) ExpenseDetail.fromJson(Map<String, dynamic>.from(e)),
        ];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<double>(0, (sum, e) => sum + e.jumlah);
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppPageBar(
        title: widget.kategoriNama,
        backIcon: Icons.chevron_left,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Text(
                _error!,
                style: const TextStyle(color: AppPalette.muted),
              ),
            )
          : _items.isEmpty
          ? const Center(
              child: Text(
                'Belum ada pengeluaran pada kategori ini',
                style: TextStyle(color: AppPalette.muted),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Total Pengeluaran',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppPalette.muted,
                          ),
                        ),
                      ),
                      Text(
                        _rp.format(total),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final item in _items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      title: Text(
                        item.nama.isEmpty ? widget.kategoriNama : item.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                      subtitle: Text(
                        item.waktu == null
                            ? item.tanggal
                            : _tgl.format(item.waktu!),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppPalette.muted,
                        ),
                      ),
                      trailing: Text(
                        _rp.format(item.jumlah),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w800,
                          color: AppPalette.danger,
                        ),
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PengeluaranDetailPage(item: item),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
