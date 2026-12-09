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

class OmsetSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const OmsetSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => AppSearchField(
    controller: controller,
    onChanged: onChanged,
    hintText: 'Cari nota atau pelanggan',
    height: 48,
  );
}

class OmsetFilterButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool hasActiveFilter;

  const OmsetFilterButton({
    super.key,
    required this.onTap,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    const primaryColor = AppPalette.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          color: hasActiveFilter ? primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasActiveFilter
                ? primaryColor
                : Colors.black.withValues(alpha: 0.06),
          ),
          boxShadow: [
            if (hasActiveFilter)
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Icon(
          Icons.tune_rounded,
          size: 22,
          color: hasActiveFilter ? Colors.white : Colors.black87,
        ),
      ),
    );
  }
}

class OmsetSearchFilterRow extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilterTap;
  final bool hasActiveFilter;

  const OmsetSearchFilterRow({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.onFilterTap,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OmsetSearchField(
            controller: searchController,
            onChanged: onSearchChanged,
          ),
        ),
        const SizedBox(width: 10),
        OmsetFilterButton(onTap: onFilterTap, hasActiveFilter: hasActiveFilter),
      ],
    );
  }
}
