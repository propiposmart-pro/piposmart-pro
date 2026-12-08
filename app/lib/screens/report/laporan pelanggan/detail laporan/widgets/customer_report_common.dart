import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

const crInk = Color(0xFF111827);
const crMuted = Color(0xFF6B7280);
const crLabel = Color(0xFF9CA3AF);
const crLine = Color(0xFFF1F3F6);
const crPageBg = Color(0xFFF6F7FB);
const crBlue = Color(0xFF2563EB);
const crBlueBg = Color(0xFFDBEAFE);
const crPink = Color(0xFFEC4899);
const crOrange = Color(0xFFEA580C);
const crOrangeBg = Color(0xFFFFEDD5);
const crGreen = Color(0xFF15803D);
const crGreenBg = Color(0xFFDCFCE7);

final crMoney = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

BoxDecoration crCardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  boxShadow: const [
    BoxShadow(color: Color(0x0F000000), blurRadius: 20, offset: Offset(0, 6)),
  ],
);

class CrSearchBox extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool autofocus;
  final String hintText;
  const CrSearchBox({
    super.key,
    required this.controller,
    required this.onChanged,
    this.autofocus = false,
    this.hintText = 'Cari nota atau nama pelanggan',
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: crLabel, fontSize: 14),
        prefixIcon: const Icon(Icons.search_rounded, color: crLabel),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: crLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: crLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.primary),
        ),
      ),
    );
  }
}

class CrBar extends StatelessWidget {
  final double width;
  final double height;
  const CrBar({super.key, required this.width, required this.height});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    margin: const EdgeInsets.symmetric(vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFE5E7EB),
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

class CrCaption extends StatelessWidget {
  final String text;
  const CrCaption(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: crLabel,
      fontSize: 10.5,
      letterSpacing: 0.5,
      fontWeight: AppFont.w700,
    ),
  );
}

class CrPill extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  const CrPill({
    super.key,
    required this.text,
    required this.fg,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: AppFont.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class CrInfoBox extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;
  const CrInfoBox({
    super.key,
    required this.icon,
    required this.text,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: crCardDecoration(),
      child: Column(
        children: [
          Icon(icon, size: 36, color: crLabel),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: crMuted, fontSize: 13.5),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 10),
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ],
      ),
    );
  }
}

class CrSectionLabel extends StatelessWidget {
  final String text;
  const CrSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: crInk,
      fontSize: 13.5,
      fontWeight: AppFont.w700,
    ),
  );
}

/// Kontrol segmen: satu jalur abu-abu dengan indikator putih yang meluncur
/// halus ke segmen terpilih.
class CrSegmented extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const CrSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final n = labels.length;
    final idx = selectedIndex < 0 ? 0 : selectedIndex;
    final x = n <= 1 ? 0.0 : -1.0 + 2.0 * idx / (n - 1);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFECEEF3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment(x, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          color: i == selectedIndex
                              ? AppPalette.primary
                              : crMuted,
                          fontSize: 12.5,
                          fontWeight: i == selectedIndex
                              ? AppFont.w700
                              : AppFont.w500,
                        ),
                        child: Text(labels[i], maxLines: 1),
                      ),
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

/// Normalisasi nilai jenis kelamin ('L'/'P'/'Pria'/'Wanita'...) ke 'Pria'/'Wanita'/''.
String crGenderLabel(String? g) {
  final v = (g ?? '').trim().toLowerCase();
  if (v.contains('wanita') || v.contains('perempuan') || v == 'p') {
    return 'Wanita';
  }
  if (v.contains('pria') || v.contains('laki') || v == 'l') return 'Pria';
  return '';
}
