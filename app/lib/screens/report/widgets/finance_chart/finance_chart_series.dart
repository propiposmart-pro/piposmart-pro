import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/data/models/report_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/trend_label.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_summary_chart_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/business_trend_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_metric_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_profit_highlight.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_combined_chart.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_legend_item.dart';

enum FinanceChartSeries { profit, income, sales, expense }
