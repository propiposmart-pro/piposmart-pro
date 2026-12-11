import 'package:flutter/material.dart';

/// Pembungkus kartu item: sudut membulat dengan garis tepi tipis.
class TicketShell extends StatelessWidget {
  final Widget child;
  final Color color;
  final Color shadowColor;
  final double notchY;

  const TicketShell({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.shadowColor = const Color(0x1AD71F3A),
    this.notchY = 0.5,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: shadowColor),
      ),
      child: child,
    );
  }
}
