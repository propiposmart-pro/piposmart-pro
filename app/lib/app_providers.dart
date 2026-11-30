// lib/app_providers.dart
//
// Semua provider didaftarkan di sini.
// Import file ini di main.dart dan gunakan AppProviders.build().

import 'package:piposmart_pro/providers/referral_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/providers/addon_provider.dart';
import 'package:piposmart_pro/providers/subscription_provider.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';
import 'package:piposmart_pro/providers/customer_deposit_provider.dart';
import 'package:piposmart_pro/providers/deposit_report_provider.dart';
import 'package:piposmart_pro/providers/content_provider.dart';
import 'package:piposmart_pro/providers/diskon_provider.dart';
import 'package:piposmart_pro/providers/item_provider.dart';
import 'package:piposmart_pro/providers/iap_provider.dart';
import 'package:piposmart_pro/providers/kategori_pengeluaran_provider.dart';
import 'package:piposmart_pro/providers/koin_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/providers/metode_pembayaran_provider.dart';
import 'package:piposmart_pro/providers/nobu_payment_provider.dart';
import 'package:piposmart_pro/providers/notaprint_provider.dart';
import 'package:piposmart_pro/providers/notification_provider.dart';
import 'package:piposmart_pro/providers/parfum_provider.dart';
import 'package:piposmart_pro/providers/payroll_provider.dart';
import 'package:piposmart_pro/providers/pegawai_provider.dart';
import 'package:piposmart_pro/providers/pengeluaran_provider.dart';
import 'package:piposmart_pro/providers/permission_provider.dart';
import 'package:piposmart_pro/providers/register_provider.dart';
import 'package:piposmart_pro/providers/report_provider.dart';
import 'package:piposmart_pro/providers/role_provider.dart';
import 'package:piposmart_pro/providers/service_provider.dart';
import 'package:piposmart_pro/providers/setting_nota_provider.dart';
import 'package:piposmart_pro/providers/setting_provider.dart';
import 'package:piposmart_pro/providers/status_provider.dart';
import 'package:piposmart_pro/providers/summary_provider.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/providers/work_log_provider.dart';
import 'package:piposmart_pro/providers/attendance_provider.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';

class AppProviders {
  /// Bungkus [child] dengan seluruh provider yang dibutuhkan aplikasi.
  static Widget build({
    required AuthProvider authProvider,
    required Widget child,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => CustomerDepositProvider()),
        ChangeNotifierProvider(create: (_) => DepositReportProvider()),
        ChangeNotifierProvider(create: (_) => ContentProvider()),
        ChangeNotifierProvider(create: (_) => ParfumProvider()),
        ChangeNotifierProvider(create: (_) => PayrollProvider()),
        ChangeNotifierProvider(create: (_) => DiskonProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => NotaPrintProvider()),
        ChangeNotifierProvider(create: (_) => ReportProvider()),
        ChangeNotifierProvider(create: (_) => KategoriPengeluaranProvider()),
        ChangeNotifierProvider(create: (_) => PengeluaranProvider()),
        ChangeNotifierProvider(create: (_) => AppProvider()),
        ChangeNotifierProxyProvider<AppProvider, SubscriptionProvider>(
          create: (_) => SubscriptionProvider(),
          update: (_, app, sub) =>
              (sub ?? SubscriptionProvider())..onOutletChanged(app.outlet?.id),
        ),
        ChangeNotifierProxyProvider<SubscriptionProvider, AddonProvider>(
          create: (_) => AddonProvider(),
          update: (_, sub, addon) =>
              (addon ?? AddonProvider())..applyPlanFeatures(sub.features),
        ),
        ChangeNotifierProvider(create: (_) => PaymentMethodProvider()),
        ChangeNotifierProvider(create: (_) => NobuPaymentProvider()),
        ChangeNotifierProvider(create: (_) => NotaSettingsProvider()),
        ChangeNotifierProvider(create: (_) => ItemProvider()),
        ChangeNotifierProvider(create: (_) => RegisterProvider()),
        ChangeNotifierProvider(create: (_) => SettingProvider()),
        ChangeNotifierProvider(create: (_) => RoleProvider()),
        ChangeNotifierProvider(create: (_) => PegawaiProvider()),
        ChangeNotifierProvider(create: (_) => StatusProvider()),
        ChangeNotifierProvider(create: (_) => SummaryProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => KoinProvider()),
        ChangeNotifierProvider(create: (_) => IapProvider()),
        ChangeNotifierProvider(create: (_) => LaporanProvider()),
        ChangeNotifierProvider(create: (_) => ReferralProvider()),
        ChangeNotifierProvider(create: (_) => PermissionProvider()),
        ChangeNotifierProvider(create: (_) => WorkLogProvider()),
        ChangeNotifierProvider(create: (_) => AttendanceProvider()),
        ChangeNotifierProvider(create: (_) => InventoryProvider()),
      ],
      child: child,
    );
  }
}
