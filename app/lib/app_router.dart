import 'package:piposmart_pro/screens/help/pusat_bantuan_screen.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/screens/settings/support_chat_screen.dart';
import 'dart:io';
import 'package:piposmart_pro/screens/auth/login_screen.dart';
import 'package:piposmart_pro/screens/auth/register_master_screen.dart';
import 'package:piposmart_pro/screens/auth/onboarding_screen.dart';
import 'package:piposmart_pro/screens/auth/splash_screen.dart';
import 'package:piposmart_pro/screens/auth/forgot_password_screen.dart';
import 'package:piposmart_pro/screens/home/home_screen.dart';
import 'package:piposmart_pro/screens/home/notification_screen.dart';
import 'package:piposmart_pro/screens/operational/customer/customer_list_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/employee_list_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/kelola_karyawan_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/work_log/work_log_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/salary_settings_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/attendance/owner/attendance_dashboard_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/employee_attendance_screen.dart';
import 'package:piposmart_pro/screens/operational/outlet/outlet_list_screen.dart';
import 'package:piposmart_pro/screens/settings/layanan_menu_screen.dart';
import 'package:piposmart_pro/screens/operational/services/add_service_screen.dart';
import 'package:piposmart_pro/screens/operational/services/service_list_screen.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/payment_page.dart';
import 'package:piposmart_pro/screens/operational/pengeluaran/pengeluaran_list_screen.dart';
import 'package:piposmart_pro/screens/settings/diskon/diskon_list_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_screen.dart';
import 'package:piposmart_pro/screens/settings/item/item_list_screen.dart';
import 'package:piposmart_pro/screens/settings/parfum/parfum_list_screen.dart';
import 'package:piposmart_pro/screens/settings/role/role_list_screen.dart';
import 'package:piposmart_pro/screens/settings/setting_screen.dart';
import 'package:piposmart_pro/screens/settings/membership/membership_screen.dart';
import 'package:piposmart_pro/screens/settings/tentangKami/tutorial_screen.dart';
import 'package:piposmart_pro/screens/report/report_screen.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/customer_detail_report_screen.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/ringkasan/customer_report_screen.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/loyalitas/loyalty_report_screen.dart';
import 'package:piposmart_pro/screens/report/laporan%20transakasi/ringkasan_transaksi/transaksi_per_layanan_screen.dart';

class AppRouter {
  static Map<String, WidgetBuilder> get routes => {
    '/': (context) => const SplashScreen(),
    '/onboarding': (context) => const OnboardingScreen(),
    '/login': (context) {
      final argument = ModalRoute.of(context)?.settings.arguments;
      return LoginScreen(initialEmail: argument is String ? argument : null);
    },
    '/register': (context) => const RegisterMasterScreen(),
    '/forgot-password': (context) => const ForgotPasswordScreen(),
    '/home': (context) => const HomeScreen(),
    '/setup-outlet': (context) =>
        Platform.isIOS ? const HomeScreen() : const LoginScreen(),
    '/kelola-layanan': (context) => const LayananMenuScreen(),
    '/service-list': (context) => const ServiceListScreen(),
    '/add-service': (context) => const AddServiceScreen(),
    '/customer-list': (context) => const CustomerListScreen(),
    '/pegawai-list': (context) => const KelolaKaryawanScreen(),
    '/pegawai-data': (context) => const EmployeeListScreen(),
    '/pegawai-log-kerja': (context) => const WorkLogScreen(),
    '/pegawai-gaji': (context) => const SalarySettingsScreen(),
    '/pegawai-absen': (context) => const AttendanceDashboardScreen(),
    '/employee-attendance': (context) => const EmployeeAttendanceScreen(),
    '/laporan': (context) => const ReportScreen(),
    '/expense-list': (context) => const PengeluaranListScreen(),
    '/parfum-list': (context) => const ParfumListScreen(),
    '/diskon-list': (context) => const DiskonListScreen(),
    '/item-list': (context) => const InventoryScreen(),
    '/item-cuci-list': (context) => const ItemListScreen(),
    '/manage-outlet': (context) => const OutletListScreen(),
    '/notifications': (context) => const NotificationScreen(),
    '/kelola-role': (context) => const RoleListScreen(),
    '/membership': (context) => const MembershipScreen(),
    '/tutorial': (context) => const TutorialScreen(),
    '/pusat-bantuan': (context) => const PusatBantuanScreen(),
    // Rute lama (koin/aktivasi/add-on) diarahkan ke membership.
    '/aktivasi-akun': (context) => const MembershipScreen(),
    '/coin-management': (context) => const MembershipScreen(),
    '/addon-purchases': (context) => const MembershipScreen(),
    '/service-report': (context) => const TransaksiPerLayananScreen(),
    '/customer-summary': (context) => const CustomerReportScreen(),
    '/customer-growth': (context) => const CustomerDetailReportScreen(),
    '/loyalty-report': (context) => const LoyaltyReportScreen(),
    '/outlet-list': (context) => const OutletListScreen(),
    '/settings': (context) => const SettingScreen(),
  };

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    if (settings.name == '/payment') {
      return MaterialPageRoute(builder: (context) => const PaymentPage());
    }
    if (settings.name == '/support-chat') {
      return MaterialPageRoute(builder: (context) => const SupportChatScreen());
    }
    return null;
  }
}
