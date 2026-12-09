import 'dart:convert';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';

class OmsetCountDateRow extends StatelessWidget {
  final int count;
  final String dateLabel;

  const OmsetCountDateRow({
    super.key,
    required this.count,
    required this.dateLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          dateLabel,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: Colors.black54,
          ),
        ),
        Text(
          '$count Transaksi',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
