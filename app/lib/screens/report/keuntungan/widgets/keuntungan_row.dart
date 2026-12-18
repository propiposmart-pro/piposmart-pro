import 'package:flutter/material.dart';

class KeuntunganRow {
  final String label;
  final String value;
  final bool bold;
  final VoidCallback? onTap;
  const KeuntunganRow(this.label, this.value, {this.bold = false, this.onTap});
}
