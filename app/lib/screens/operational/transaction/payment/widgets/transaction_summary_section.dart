import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/unit_label.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class TransactionSummarySection extends StatefulWidget {
  final List cartItems;

  const TransactionSummarySection({super.key, required this.cartItems});

  @override
  State<TransactionSummarySection> createState() =>
      _TransactionSummarySectionState();
}

class _TransactionSummarySectionState extends State<TransactionSummarySection> {
  bool showDetail = false;
  static const _animDuration = Duration(milliseconds: 250);
  static const _animCurve = Curves.easeInOutCubic;

  final currencyFormatter = NumberFormat.currency(
    locale: 'id',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEDEEF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          InkWell(
            onTap: () => setState(() => showDetail = !showDetail),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${widget.cartItems.length} layanan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w500,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: showDetail ? 0.5 : 0,
                  duration: _animDuration,
                  curve: _animCurve,
                  child: const Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),

          ClipRect(
            child: AnimatedSize(
              duration: _animDuration,
              curve: _animCurve,
              alignment: Alignment.topCenter,
              child: showDetail
                  ? Column(
                      children: [
                        const SizedBox(height: 14),
                        ...widget.cartItems.asMap().entries.map((entry) {
                          final item = entry.value;
                          final qty = item.qty % 1 == 0
                              ? item.qty.toInt()
                              : item.qty;

                          return _buildSummaryItem(item, qty);
                        }),
                      ],
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(dynamic item, dynamic qty) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Thumbnail besar, gaya kartu keranjang
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Image.asset(
              item.iconPath,
              errorBuilder: (c, e, s) => const Icon(
                Icons.local_laundry_service,
                size: 28,
                color: AppPalette.primary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.categoryName,
                  style: const TextStyle(
                    fontWeight: AppFont.w800,
                    fontSize: 15,
                    color: AppPalette.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  item.serviceName,
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 12,
                    fontWeight: AppFont.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  '$qty ${displayUnitLabel(item.unit)} x ${currencyFormatter.format(item.price)}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                currencyFormatter.format(item.subtotal),
                style: const TextStyle(
                  fontWeight: AppFont.w900,
                  fontSize: 15,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${item.duration} ${item.durationUnit}',
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 11,
                    fontWeight: AppFont.w700,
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
