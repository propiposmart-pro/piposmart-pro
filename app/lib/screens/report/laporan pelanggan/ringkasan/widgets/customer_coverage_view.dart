import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';

/// Tampilan utama Laporan Pelanggan: ringkasan periode, lalu daftar pelanggan
/// yang sudah dan belum bertransaksi. Yang belum bisa langsung dihubungi.
class CustomerCoverageView extends StatefulWidget {
  final String startDate;
  final String endDate;
  final String periodLabel;

  const CustomerCoverageView({
    super.key,
    required this.startDate,
    required this.endDate,
    required this.periodLabel,
  });

  @override
  State<CustomerCoverageView> createState() => _CustomerCoverageViewState();
}

class _CustomerCoverageViewState extends State<CustomerCoverageView> {
  static const _sudahColor = Color(0xFF16A34A);
  static const _belumColor = AppPalette.primary;

  Future<Map<String, dynamic>>? _future;
  bool _showSudah = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant CustomerCoverageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startDate != widget.startDate ||
        oldWidget.endDate != widget.endDate) {
      setState(() => _future = _load());
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final token = context.read<AuthProvider>().token ?? '';
    final url = Uri(
      path: ApiEndpoints.customerCoverage,
      queryParameters: {
        'start_date': widget.startDate,
        'end_date': widget.endDate,
      },
    ).toString();
    final response = await ApiClient.get(url, token: token);
    if (response.statusCode != 200) {
      throw Exception(response.statusCode);
    }
    return Map<String, dynamic>.from(jsonDecode(response.body)['data'] as Map);
  }

  void _reload() => setState(() => _future = _load());

  static String _rupiah(num v) {
    final s = v.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return 'Rp$b';
  }

  static String _tgl(String? ymd) {
    if (ymd == null || ymd.isEmpty) return '';
    final p = ymd.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : ymd;
  }

  Future<void> _ajakDatang(Map<String, dynamic> r) async {
    final hp = (r['no_hp'] ?? '').toString().replaceAll(RegExp(r'\D'), '');
    if (hp.isEmpty) return;
    final phone = hp.startsWith('0') ? '62${hp.substring(1)}' : hp;
    final nama = (r['nama'] ?? '').toString();
    final text =
        'Halo $nama, sudah lama tidak mampir. Yuk cuci lagi di tempat kami!';
    final uri = Uri.https('wa.me', '/$phone', {'text': text});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('Gagal memuat. Coba lagi'),
              ),
            ),
          );
        }
        final d = snapshot.data!;
        final sudah = (d['sudah'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final belum = (d['belum'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final totalPel = (d['total_pelanggan'] ?? 0) as num;
        final sudahCount = (d['sudah_count'] ?? 0) as num;
        final belumCount = (d['belum_count'] ?? 0) as num;
        final totalNilai = (d['total_nilai'] ?? 0) as num;
        final totalNota = (d['total_nota'] ?? 0) as num;
        final persen = totalPel == 0 ? 0 : (sudahCount / totalPel * 100);

        final list = _showSudah ? sudah : belum;
        final q = _query.trim().toLowerCase();
        final filtered = q.isEmpty
            ? list
            : list.where((r) {
                final n = (r['nama'] ?? '').toString().toLowerCase();
                final h = (r['no_hp'] ?? '').toString();
                final k = (r['kode'] ?? '').toString().toLowerCase();
                return n.contains(q) || h.contains(q) || k.contains(q);
              }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Ringkasan periode ─────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFB0202E), Color(0xFFD62B3F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppPalette.primary.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.periodLabel,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$sudahCount dari ${totalPel.toInt()} pelanggan sudah datang',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: persen / 100,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _stat('Nota', '${totalNota.toInt()}'),
                      _stat('Omset', _rupiah(totalNilai)),
                      _stat('Belum datang', '${belumCount.toInt()}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Pilihan sudah / belum ─────────────────────
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF1E7E3)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _segment(
                      label: 'Sudah transaksi',
                      count: sudah.length,
                      active: _showSudah,
                      color: _sudahColor,
                      onTap: () => setState(() => _showSudah = true),
                    ),
                  ),
                  Expanded(
                    child: _segment(
                      label: 'Belum transaksi',
                      count: belum.length,
                      active: !_showSudah,
                      color: _belumColor,
                      onTap: () => setState(() => _showSudah = false),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── Cari ──────────────────────────────────────
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari nama, nomor HP, atau ID pelanggan',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFF1E7E3)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFF1E7E3)),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // ── Daftar ────────────────────────────────────
            if (filtered.isEmpty)
              EmptyStateWidget(
                message: _showSudah
                    ? 'Belum ada pelanggan yang datang pada periode ini'
                    : 'Semua pelanggan sudah datang pada periode ini',
              )
            else
              for (final r in filtered) _card(r),
          ],
        );
      },
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _segment({
    required String label,
    required int count,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: active ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: active ? Colors.white : AppPalette.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final nama = (r['nama'] ?? '-').toString();
    final hp = (r['no_hp'] ?? '').toString();
    final nota = (r['jumlah_nota'] ?? 0) as num;
    final nilai = (r['total_nilai'] ?? 0) as num;
    final initial = nama.isEmpty ? '?' : nama.characters.first.toUpperCase();
    final sudah = _showSudah;

    final String subtitle = sudah
        ? '${nota.toInt()} nota · ${_rupiah(nilai)}'
        : (r['last_transaksi'] == null
              ? 'Belum pernah transaksi'
              : 'Terakhir ${_tgl(r['last_transaksi']?.toString())}');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1E7E3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: (sudah ? _sudahColor : _belumColor).withValues(
              alpha: 0.12,
            ),
            child: Text(
              initial,
              style: TextStyle(
                color: sudah ? _sudahColor : _belumColor,
                fontWeight: AppFont.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hp.isEmpty ? subtitle : '$hp · $subtitle',
                  maxLines: 2,
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          if (!sudah && hp.isNotEmpty)
            IconButton(
              tooltip: 'Ajak datang lagi via WhatsApp',
              onPressed: () => _ajakDatang(r),
              icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
            ),
        ],
      ),
    );
  }
}
