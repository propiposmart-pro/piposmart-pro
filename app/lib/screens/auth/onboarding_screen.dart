import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_brand_logo.dart';
import 'widgets/auth_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'widgets/auth_hero_background.dart';
import 'package:piposmart_pro/core/service/fcm_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  static const seenKey = 'has_seen_first_run_onboarding_v2';
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;
  bool _finishing = false;
  static const _slides = [
    _Slide(
      'Kelola Penjualan & Antrian Lebih Cepat',
      'Catat pesanan laundry, pantau status pengerjaan, dan kelola pembayaran pelanggan.',
      'Lanjut',
      ['Kasir Kilat', 'Absensi Karyawan', 'Bayar via QRIS'],
    ),
    _Slide(
      'Pantau Penjualan & Laporan Real-Time',
      'Lihat penjualan dan jumlah transaksi per periode, serta pantau stok barang lewat Inventori.',
      'Lanjut',
      ['Rekap Shift', 'Omzet Real-Time', 'Inventori'],
    ),
    _Slide(
      'Kirim Nota via WhatsApp',
      'Pilih format teks atau gambar struk, lalu lanjutkan pengiriman ke pelanggan lewat WhatsApp.',
      'Mulai Sekarang',
      ['Nota WhatsApp', 'Format Teks', 'Format Gambar'],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final asset in const [
        'assets/asset_piposmartPro/mascots/Flying red-caped P mascot-6.png',
        'assets/asset_piposmartPro/mascots/Professional hero vinyl mascot-2.png',
        'assets/asset_piposmartPro/mascots/Waving Red-Hooded Assistant Mascot-5.png',
      ]) {
        precacheImage(AssetImage(asset), context);
      }
    });
  }

  Future<void> _finish({bool requestNotifications = false}) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
      if (requestNotifications) {
        await FCMService.ensureNotificationReadiness(
          context: context,
          promptIfNeeded: true,
          reason: 'onboarding_finish',
        );
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(OnboardingScreen.seenKey, true);
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _next() async {
    if (_index < 2) {
      await _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      await _finish(requestNotifications: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_index];
    final screen = Scaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              CustomPaint(
                painter: const AuthHeroBackground(),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                          child: Row(
                            children: [
                              const AppBrandLogo(width: 180, height: 58),
                              const Spacer(),
                              TextButton(
                                onPressed: _finish,
                                child: const Text(
                                  'Lewati',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                          child: Row(
                            children: List.generate(
                              3,
                              (i) => Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  height: 4,
                                  margin: EdgeInsets.only(
                                    right: i == 2 ? 0 : 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i <= _index
                                        ? Colors.white
                                        : const Color(0x55FFFFFF),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: PageView.builder(
                          controller: _controller,
                          allowImplicitScrolling: true,
                          itemCount: 3,
                          onPageChanged: (i) => setState(() => _index = i),
                          itemBuilder: (_, i) =>
                              _SlideView(slide: _slides[i], step: i),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          3,
                          (i) => AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: i == _index ? 18 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i == _index
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFD9DDE2),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                        child: SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _finishing ? null : _next,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppPalette.primary,
                              disabledBackgroundColor: AppPalette.primary,
                              foregroundColor: Colors.white,
                              overlayColor: Colors.white,
                              elevation: 5,
                              shadowColor: const Color(0x55EF4444),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: _finishing
                                ? const CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  )
                                : Text(
                                    slide.cta,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _finishing ? null : _finish,
                        child: const Text.rich(
                          TextSpan(
                            text: 'Sudah punya akun? ',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF8B929C),
                            ),
                            children: [
                              TextSpan(
                                text: 'Masuk',
                                style: TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return withAuthTheme(context, screen);
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide, required this.step});
  final _Slide slide;
  final int step;
  static const _mascots = [
    'assets/asset_piposmartPro/mascots/Flying red-caped P mascot-6.png',
    'assets/asset_piposmartPro/mascots/Professional hero vinyl mascot-2.png',
    'assets/asset_piposmartPro/mascots/Waving Red-Hooded Assistant Mascot-5.png',
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (constraints.maxHeight - 24)
              .clamp(0.0, double.infinity)
              .toDouble(),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FloatingFeatures(
              asset: _mascots[step],
              labels: slide.badges,
              step: step,
              height: (constraints.maxHeight * .47)
                  .clamp(208.0, 340.0)
                  .toDouble(),
            ),
            const SizedBox(height: 16),
            _PreviewCard(step: step),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.textScalerOf(context).scale(19) * 2.2,
              ),
              child: Align(
                child: Text(
                  slide.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF10192D),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.textScalerOf(context).scale(12) * 4.2,
              ),
              child: Text(
                slide.body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Color(0xFF52647C),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HeroMascot extends StatelessWidget {
  const _HeroMascot({required this.asset, required this.size});
  final String asset;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [Color(0x30EF4444), Color(0x00EF4444)]),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Image.asset(asset, fit: BoxFit.contain),
    ),
  );
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.step});
  final int step;
  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFF0F1F3)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D18283D),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );
    if (step != 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: decoration,
        child: step == 1 ? const _SalesPreview() : const _ReceiptPreview(),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: decoration,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ringkasan Pesanan',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Contoh',
                style: TextStyle(color: Color(0xFF52647C), fontSize: 10),
              ),
            ],
          ),
          SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Budi Santoso',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'TRX-0004 · Estimasi besok',
                      style: TextStyle(fontSize: 10, color: Color(0xFF52647C)),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Rp 60.000',
                    style: TextStyle(
                      color: Color(0xFFEF4444),
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Divider(color: Color(0xFFE5EAF0)),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _StatusPill('Proses', pending: true),
              _StatusPill('Lunas'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SalesPreview extends StatefulWidget {
  const _SalesPreview();

  @override
  State<_SalesPreview> createState() => _SalesPreviewState();
}

class _SalesPreviewState extends State<_SalesPreview> {
  // Contoh penjualan harian dalam ribuan rupiah.
  static const _dailySales = [650, 800, 1000, 1100, 1250, 1550, 2100];
  static final _points = _dailySales.map((amount) => amount / 2100).toList();
  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  int _selected = 6;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Expanded(
            child: Text(
              'Ringkasan Penjualan',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
          SizedBox(width: 8),
          Text(
            '7 hari · Contoh',
            style: TextStyle(fontSize: 10, color: Color(0xFF52647C)),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Text(
        'Total Penjualan',
        style: TextStyle(fontSize: 11, color: Color(0xFF52647C)),
      ),
      const Text(
        'Rp 8.450.000',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: Color(0xFF10192D),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        '${_days[_selected]} · Rp ${(_dailySales[_selected] / 1000).toStringAsFixed(2).replaceAll('.', ',')} juta',
        style: const TextStyle(fontSize: 11, color: Color(0xFF52647C)),
      ),
      LayoutBuilder(
        builder: (_, box) {
          void select(double x) {
            final next = (x / box.maxWidth * (_points.length - 1))
                .round()
                .clamp(0, _points.length - 1)
                .toInt();
            if (_selected != next) setState(() => _selected = next);
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (event) => select(event.localPosition.dx),
            onHorizontalDragUpdate: (event) => select(event.localPosition.dx),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 800),
              builder: (_, reveal, child) => CustomPaint(
                size: Size(box.maxWidth, 56),
                painter: _SalesSparkline(_points, _selected, reveal),
              ),
            ),
          );
        },
      ),
      const Divider(color: Color(0xFFE5EAF0)),
      const _PreviewStats([
        ('142', 'Total Transaksi'),
        ('Rp 1.207.143', 'Rata-rata Harian'),
      ]),
    ],
  );
}

class _SalesSparkline extends CustomPainter {
  const _SalesSparkline(this.values, this.selected, this.reveal);
  final List<double> values;
  final int selected;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    const red = Color(0xFFEF4444);
    final points = List.generate(
      values.length,
      (i) => Offset(
        4 + i * (size.width - 8) / (values.length - 1),
        size.height - 4 - values[i] * (size.height - 8),
      ),
    );
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final middle = (previous.dx + current.dx) / 2;
      line.cubicTo(
        middle,
        previous.dy,
        middle,
        current.dy,
        current.dx,
        current.dy,
      );
    }
    final fill = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * reveal, size.height));
    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x44EF4444), Color(0x00EF4444)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = red
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(points[selected], 4, Paint()..color = red);
    canvas.drawCircle(points[selected], 2, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SalesSparkline oldDelegate) =>
      oldDelegate.selected != selected || oldDelegate.reveal != reveal;
}

class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Format Nota',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Color(0xFF263044),
              ),
            ),
          ),
          SizedBox(width: 8),
          Text(
            'WhatsApp · Contoh',
            style: TextStyle(fontSize: 10, color: Color(0xFF52647C)),
          ),
        ],
      ),
      SizedBox(height: 12),
      _ReceiptFormat(
        Icons.receipt_long_outlined,
        'Kirim sebagai Teks',
        'Nota dalam bentuk pesan chat.',
      ),
      SizedBox(height: 8),
      _ReceiptFormat(
        Icons.image_outlined,
        'Kirim sebagai Gambar',
        'Nota dalam bentuk gambar struk.',
      ),
    ],
  );
}

class _ReceiptFormat extends StatelessWidget {
  const _ReceiptFormat(this.icon, this.title, this.description);
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F7FA),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF15805C)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(fontSize: 11, color: Color(0xFF52647C)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PreviewStats extends StatelessWidget {
  const _PreviewStats(this.labels, {this.highlightMiddle = false});
  final List<(String, String)> labels;
  final bool highlightMiddle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: List.generate(
      labels.length,
      (index) => Expanded(
        child: Column(
          children: [
            Text(
              labels[index].$1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: highlightMiddle && index == 1
                    ? const Color(0xFF15805C)
                    : const Color(0xFF263044),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              labels[index].$2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Color(0xFF52647C)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label, {this.pending = false});
  final String label;
  final bool pending;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: pending ? const Color(0xFFFFEEEE) : const Color(0xFFE8F8F0),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: pending ? const Color(0xFFB42323) : const Color(0xFF147353),
        fontSize: 9,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _FloatingFeatures extends StatelessWidget {
  const _FloatingFeatures({
    required this.asset,
    required this.labels,
    required this.step,
    required this.height,
  });
  final String asset;
  final List<String> labels;
  final int step;
  final double height;

  static const _icons = [
    [Icons.bolt_outlined, Icons.badge_outlined, Icons.qr_code],
    [Icons.receipt_long_outlined, Icons.show_chart, Icons.inventory_2_outlined],
    [Icons.chat_outlined, Icons.receipt_long_outlined, Icons.image_outlined],
  ];

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, bounds) => Stack(
            alignment: Alignment.center,
            children: [
              _HeroMascot(
                asset: asset,
                size: (height * .84)
                    .clamp(185.0, bounds.maxWidth.clamp(185.0, 280.0))
                    .toDouble(),
              ),
              Positioned(top: 12, left: 0, child: _badge(0, bounds.maxWidth)),
              Positioned(top: 36, right: 0, child: _badge(1, bounds.maxWidth)),
              Positioned(
                bottom: 10,
                left: step == 1 ? 16 : null,
                right: step == 1 ? null : 16,
                child: _badge(2, bounds.maxWidth),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _badge(int index, double width) => Container(
    constraints: BoxConstraints(maxWidth: width * .48),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFE5EAF0)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1018283D),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_icons[step][index], size: 16, color: const Color(0xFFC72834)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            labels[index],
            style: const TextStyle(
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: Color(0xFF263044),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Slide {
  const _Slide(this.title, this.body, this.cta, this.badges);
  final String title, body, cta;
  final List<String> badges;
}
