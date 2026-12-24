import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PendapatanIncomeSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const PendapatanIncomeSearchField({
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => AppSearchField(
    controller: controller,
    onChanged: onChanged,
    onClear: () {
      controller.clear();
      onChanged('');
    },
    hintText: 'Cari nota, nama, atau ID pelanggan',
    height: 52,
  );
}
