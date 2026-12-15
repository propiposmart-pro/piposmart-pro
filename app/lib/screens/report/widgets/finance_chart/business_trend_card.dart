import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/data/models/report_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_donut_chart.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class BusinessTrendCard extends StatefulWidget {
  final List<ChartDataFinance> data;
  final bool isLoading;
  final bool isExpanded;
  final String periodLabel;
  final VoidCallback onToggle;
  final VoidCallback onFilterTap;

  const BusinessTrendCard({
    super.key,
    required this.data,
    required this.isLoading,
    required this.isExpanded,
    required this.periodLabel,
    required this.onToggle,
    required this.onFilterTap,
  });

  @override
  State<BusinessTrendCard> createState() => _BusinessTrendCardState();
}

class _BusinessTrendCardState extends State<BusinessTrendCard> {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[200]!, width: 1.2),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: widget.onToggle,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.show_chart_rounded,
                      size: 18,
                      color: AppPalette.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Grafik Perkembangan Bisnis',
                      style: TextStyle(
                        color: AppPalette.ink,
                        fontSize: 12,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: widget.isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: widget.isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              child: Column(
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Tren Harian',
                        style: TextStyle(
                          color: AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: widget.onFilterTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 12,
                                color: AppPalette.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                widget.periodLabel,
                                style: const TextStyle(
                                  color: AppPalette.primary,
                                  fontSize: 10,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 460,
                    child: widget.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : widget.data.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    MascotAssets.emptyTren,
                                    width: 200,
                                    fit: BoxFit.contain,
                                  ),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Belum ada data',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: AppFont.w700,
                                      color: Colors.black,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Belum ada aktivitas pada periode ini',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : FinanceDonutChart(data: widget.data),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
