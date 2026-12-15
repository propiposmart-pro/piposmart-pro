import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_report_common.dart';

const _green = Color(0xFF16A34A);
const _greenBg = Color(0xFFDCFCE7);

/// Daftar pelanggan yang baru terdaftar pada periode laporan.
class CustomerNewListCard extends StatefulWidget {
  final List<CustomerGrowthCustomer> customers;

  const CustomerNewListCard({super.key, required this.customers});

  @override
  State<CustomerNewListCard> createState() => _CustomerNewListCardState();
}

class _CustomerNewListCardState extends State<CustomerNewListCard> {
  static const _collapsedCount = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final all = widget.customers;
    final shown = _expanded ? all : all.take(_collapsedCount).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _greenBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.person_add_alt_1_rounded,
                  size: 16,
                  color: _green,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Pelanggan Baru',
                  style: TextStyle(
                    color: crInk,
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: _greenBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${all.length} orang',
                  style: const TextStyle(
                    color: _green,
                    fontSize: 11.5,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (all.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Belum ada pelanggan baru pada periode ini.',
                style: TextStyle(color: crMuted, fontSize: 13),
              ),
            )
          else
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: crLine),
              _row(shown[i]),
            ],
          if (all.length > _collapsedCount)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? 'Tampilkan lebih sedikit'
                      : 'Lihat semua (${all.length})',
                  style: const TextStyle(fontWeight: AppFont.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(CustomerGrowthCustomer c) {
    final g = c.jenisKelamin.toLowerCase();
    final female = g.startsWith('p') || g.startsWith('w') || g == 'f';
    final male = g.startsWith('l') || g == 'm';
    final color = female ? crPink : (male ? crBlue : crMuted);
    final initial = c.nama.trim().isEmpty
        ? '?'
        : c.nama.trim()[0].toUpperCase();
    final phone = c.noHp.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text(
              initial,
              style: TextStyle(color: color, fontWeight: AppFont.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.nama.isEmpty ? '-' : c.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: crInk,
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
                if (phone.isNotEmpty && phone != '-')
                  Text(
                    phone,
                    style: const TextStyle(color: crMuted, fontSize: 12),
                  ),
              ],
            ),
          ),
          Text(
            c.tanggalFormatted,
            style: const TextStyle(color: crLabel, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
