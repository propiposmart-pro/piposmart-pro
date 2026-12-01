import 'package:flutter/material.dart';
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
      'Optimalkan operasional toko secara real-time, percepat checkout kasir, dan pantau status pesanan tanpa kendala.',
      'Lanjut ke Langkah 2',
      ['Smart POS Kilat', 'Cloud Sync', 'Multi Bayar QRIS'],
    ),
    _Slide(
      'Pantau Omzet & Laporan Real-Time',
      'Dapatkan rekapitulasi penjualan, laporan laba rugi, dan performa kasir harian secara otomatis tanpa ribet hitung manual.',
      'Lanjut ke Langkah 3',
      ['Smart POS Kilat', 'Laporan Real-Time', 'Auto Cloud Sync'],
    ),
    _Slide(
      'Kirim Nota & Notifikasi Otomatis',
      'Kirim nota digital instan langsung ke WhatsApp pelanggan dan pantau status pengiriman secara otomatis.',
      'Mulai Sekarang 🚀',
      ['WhatsApp API Terhubung', 'Kirim Nota Otomatis', 'Loyalty Member'],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
      if (_index == _slides.length - 1) {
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
      await _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_index];
    return Scaffold(
      backgroundColor: const Color(0xFFFFFCFB),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: [
                  const _BrandMark(),
                  const SizedBox(width: 8),
                  const Text(
                    'Piposmart PRO',
                    style: TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: const Text(
                      'Lewati',
                      style: TextStyle(
                        color: Color(0xFF8B929C),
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
                      margin: EdgeInsets.only(right: i == 2 ? 0 : 7),
                      decoration: BoxDecoration(
                        color: i == _index
                            ? const Color(0xFFEF4444)
                            : const Color(0xFFE8EBEF),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: 3,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => _SlideView(slide: _slides[i], step: i),
              ),
            ),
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
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _finishing ? null : _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _finishing
                      ? const CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        )
                      : Text(
                          slide.cta,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 12),
              child: Text.rich(
                TextSpan(
                  text: 'Sudah punya akun? ',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8B929C)),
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
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide, required this.step});
  final _Slide slide;
  final int step;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
    child: Column(
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 130,
                left: 0,
                right: 0,
                child: _PreviewCard(step: step),
              ),
              const Positioned(top: 2, child: _HeroMascot()),
              Positioned(
                top: 36,
                left: 0,
                child: _Badge(label: '✦  ${slide.badges[0]}'),
              ),
              Positioned(
                top: 24,
                right: 0,
                child: _Badge(label: '▣  ${slide.badges[1]}'),
              ),
              Positioned(
                top: 150,
                right: 0,
                child: _Badge(label: '●  ${slide.badges[2]}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          slide.title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 19,
            height: 1.1,
            fontWeight: FontWeight.w800,
            color: Color(0xFF20242B),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          slide.body,
          textAlign: TextAlign.center,
          maxLines: 3,
          style: const TextStyle(
            fontSize: 11,
            height: 1.4,
            color: Color(0xFF7A828D),
          ),
        ),
      ],
    ),
  );
}

class _HeroMascot extends StatelessWidget {
  const _HeroMascot();
  @override
  Widget build(BuildContext context) => Container(
    width: 166,
    height: 166,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [Color(0x30EF4444), Color(0x00EF4444)]),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Image.asset(
        'assets/asset_piposmartPro/mascots/onboarding_robot.png',
        fit: BoxFit.contain,
      ),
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
          color: Color(0x12000000),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    );
    if (step == 1)
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: decoration,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'RINGKASAN PENJUALAN',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 9),
                ),
                Spacer(),
                Text(
                  '+28.5% vs lalu',
                  style: TextStyle(color: Color(0xFF18A875), fontSize: 8),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'Rp 4.250.000',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 8),
            Text(
              '〰〰〰〰〰〰〰〰',
              style: TextStyle(color: Color(0xFFEF4444), fontSize: 18),
            ),
            Text(
              '64 Pesanan       Margin Laba +32%',
              style: TextStyle(fontSize: 8, color: Color(0xFF7A828D)),
            ),
          ],
        ),
      );
    if (step == 2)
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: decoration,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Nota Digital #INV-8821',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10),
                ),
                Spacer(),
                Text(
                  'Terkirim 100%',
                  style: TextStyle(color: Color(0xFF18A875), fontSize: 8),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'Auto WhatsApp Bot',
              style: TextStyle(color: Color(0xFF9AA0A8), fontSize: 8),
            ),
            SizedBox(height: 8),
            Text(
              '“Halo Kak Budi Santoso, terima kasih! Nota transaksi Anda telah terbit.”',
              style: TextStyle(fontSize: 9, color: Color(0xFF7A828D)),
            ),
          ],
        ),
      );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: decoration,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '●  ANTRIAN #04',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                ),
              ),
              Spacer(),
              Text(
                'Meja 08',
                style: TextStyle(color: Color(0xFF9AA0A8), fontSize: 9),
              ),
            ],
          ),
          SizedBox(height: 9),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kasir: Sarah (Shift 1)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '3 Item · Pesanan Kilat',
                      style: TextStyle(fontSize: 8, color: Color(0xFF9AA0A8)),
                    ),
                  ],
                ),
              ),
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
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(99),
      boxShadow: const [
        BoxShadow(
          color: Color(0x18000000),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 8,
        fontWeight: FontWeight.w700,
        color: Color(0xFF4F5863),
      ),
    ),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();
  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: const BoxDecoration(
      color: Color(0xFFEF4444),
      shape: BoxShape.circle,
    ),
    child: const Center(
      child: Text(
        'P',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 16,
        ),
      ),
    ),
  );
}

class _Slide {
  const _Slide(this.title, this.body, this.cta, this.badges);
  final String title, body, cta;
  final List<String> badges;
}
