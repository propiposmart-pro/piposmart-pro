import 'package:piposmart_pro/providers/subscription_provider.dart';
import 'package:piposmart_pro/screens/report/keuntungan/laporan_keuntungan_screen.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/screens/report/laba&rugi/laporan_laba_rugi_screen.dart';
import 'package:piposmart_pro/screens/report/omset/omset_day_screen.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_screen.dart';
import 'package:piposmart_pro/screens/report/pengeluaran/laporan_pengeluaran_screen.dart';
import 'package:piposmart_pro/screens/report/piutang/laporan_piutang_screen.dart';
import 'package:piposmart_pro/screens/report/deposit/deposit_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'menu_report_tile.dart';
import 'package:piposmart_pro/screens/report/analisa_omset/analisa_omset_screen.dart';

/// Daftar menu laporan keuangan di halaman Laporan.
class FinanceReportMenu extends StatefulWidget {
  const FinanceReportMenu({super.key});

  @override
  State<FinanceReportMenu> createState() => _FinanceReportMenuState();
}

class _FinanceReportMenuState extends State<FinanceReportMenu> {
  Future<void> _navigateTo(Widget Function(String token) builder) async {
    final token =
        await const FlutterSecureStorage().read(key: 'access_token') ?? '';
    if (!mounted) return;

    if (token.isEmpty) {
      CustomToast.show(
        context,
        message: 'Sesi habis, silakan login ulang',
        isError: true,
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (_) => LaporanProvider(),
          child: builder(token),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final planLocked =
        context.watch<SubscriptionProvider>().access?.canTransact == false;

    return Column(
      children: [
        MenuReportTile(
          title: "Laporan Penjualan",
          subtitle: "Rincian penjualan per periode",
          image: Image.asset(
            'assets/laporan/ic_omset.webp',
            width: 40,
            height: 40,
          ),
          isLocked: !auth.canReadReportAction('read_omset'),
          onTap: () => _navigateTo((token) {
            final now = DateTime.now();
            return OmsetDayScreen(
              dateLabel: DateFormat('d MMM yyyy', 'id_ID').format(now),
              date: DateFormat('yyyy-MM-dd').format(now),
              token: token,
            );
          }),
        ),
        MenuReportTile(
          title: "Analisa Omset",
          subtitle: "Pertumbuhan omset per bulan dan grafiknya",
          image: Image.asset(
            'assets/laporan/ic_omset.webp',
            width: 40,
            height: 40,
          ),
          isLocked:
              planLocked ||
              !auth.canReadReportAction('read_analisa_omset') &&
                  !auth.canReadReportAction('read_omset'),
          onTap: () => _navigateTo((token) => AnalisaOmsetScreen(token: token)),
        ),
        MenuReportTile(
          title: "Laporan Pengeluaran",
          subtitle: "Rincian pengeluaran operasional per periode",
          image: Image.asset(
            'assets/laporan/ic_pengeluaran.webp',
            width: 40,
            height: 40,
          ),
          isLocked: !auth.canReadReportAction('read_pengeluaran'),
          onTap: () =>
              _navigateTo((token) => AnalisaLaporanScreen(token: token)),
        ),
        MenuReportTile(
          title: "Laporan Pendapatan",
          subtitle: "Rincian uang masuk per metode pembayaran",
          image: Image.asset(
            'assets/laporan/ic_pendapatan.webp',
            width: 40,
            height: 40,
          ),
          isLocked: planLocked || !auth.canReadReportAction('read_pendapatan'),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const LaporanPendapatanScreen(),
              ),
            );
          },
        ),
        MenuReportTile(
          title: "Laporan Deposit",
          subtitle: "Pergerakan saldo deposit pelanggan",
          image: Image.asset(
            'assets/laporan/ic_deposit.webp',
            width: 40,
            height: 40,
          ),
          isLocked: planLocked || !auth.canReadReportAction('read_pendapatan'),
          onTap: () => _navigateTo((token) => const DepositReportScreen()),
        ),
        MenuReportTile(
          title: "Laporan Piutang Pelanggan",
          subtitle: "Rincian sisa tagihan pelanggan",
          image: Image.asset(
            'assets/laporan/ic_piutang.webp',
            width: 40,
            height: 40,
          ),
          isLocked: planLocked || !auth.canReadReportAction('read_debt'),
          onTap: () =>
              _navigateTo((token) => LaporanPiutangScreen(token: token)),
        ),
        MenuReportTile(
          title: "Laporan Laba & Rugi",
          subtitle: "Ringkasan laba rugi per periode",
          image: Image.asset(
            'assets/laporan/ic_laba_rugi.webp',
            width: 40,
            height: 40,
          ),
          isLocked: planLocked || !auth.canReadReportAction('read_profit_loss'),
          onTap: () =>
              _navigateTo((token) => LaporanLabaRugiScreen(token: token)),
        ),
        MenuReportTile(
          title: "Laporan Keuntungan",
          subtitle: "Pendapatan bersih setelah beban dan pembatalan",
          image: Image.asset(
            'assets/laporan/ic_laporan_transaksi.webp',
            width: 40,
            height: 40,
          ),
          isLocked: planLocked || !auth.canReadReportAction('read_keuntungan'),
          onTap: () =>
              _navigateTo((token) => LaporanKeuntunganScreen(token: token)),
        ),
      ],
    );
  }
}
