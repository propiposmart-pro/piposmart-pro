// File: lib/core/events/app_events.dart
import 'dart:async';

/// Base Class untuk semua event di aplikasi
abstract class AppEvent {}

// --- EVENT TRANSAKSI & OPERASIONAL ---
class OrderStatusChanged extends AppEvent {}

/// Pesanan baru tersimpan: penjualan hari ini langsung ditambah (sementara),
/// lalu diganti angka server dari refresh OrderStatusChanged.
class SalesOptimistic extends AppEvent {
  final double amount;
  SalesOptimistic(this.amount);
}

/// Pembayaran tunai/non-deposit tersimpan: pendapatan kotor dan bersih langsung
/// ditambah (sementara), lalu diganti angka server dari refresh OrderStatusChanged.
class IncomeOptimistic extends AppEvent {
  final double amount;
  IncomeOptimistic(this.amount);
}

class OutletSwitched extends AppEvent {}

class AppDataReady extends AppEvent {}

class ExpenseChanged extends AppEvent {}

/// Membership outlet berubah (pembelian, perpanjangan, atau pemberian admin).
class MembershipChanged extends AppEvent {}

/// Pengguna logout; state per-akun di provider wajib di-reset.
class UserLoggedOut extends AppEvent {}

// --- EVENT DATA MASTER ---
class ServiceDataChanged extends AppEvent {}

class CustomerDataChanged extends AppEvent {}

class DepositChanged extends AppEvent {
  final String customerId;
  DepositChanged({required this.customerId});
}

class InventoryDataChanged extends AppEvent {}

// --- EVENT DEVICE & SETTING ---
class OutletProfileUpdated extends AppEvent {}

/// Data outlet direset (tidak memicu reload penuh seperti OutletSwitched).
class OutletReset extends AppEvent {
  final String resetType;
  OutletReset(this.resetType);
}

class PrintSettingChanged extends AppEvent {}

// --- EVENT SISTEM & REAL-TIME ---
class SystemNotificationReceived extends AppEvent {
  final String title;
  final String message;
  final Map<String, dynamic>? extraData;

  SystemNotificationReceived({
    required this.title,
    required this.message,
    this.extraData,
  });
}

class SocketStatusChanged extends AppEvent {
  final bool isConnected;
  SocketStatusChanged(this.isConnected);
}

class TopupStatusChanged extends AppEvent {
  final String topupId;
  final String status;
  TopupStatusChanged({required this.topupId, required this.status});
}

class StaffActivityChanged extends AppEvent {}

class ForceLogoutRequested extends AppEvent {
  final String employeeId;
  final String reason;

  ForceLogoutRequested({required this.employeeId, required this.reason});
}

/// Dikirim saat API menolak permintaan karena langganan outlet sudah habis.
class SubscriptionExpiredDetected extends AppEvent {}

/// Fallback otoritatif dari API ketika sesi sudah dicabut di server. Tidak
/// bergantung pada koneksi WebSocket.
class SessionForceLogoutRequested extends AppEvent {
  final String reason;

  SessionForceLogoutRequested({required this.reason});
}

/// Bus Utama
final StreamController<AppEvent> appEventBus =
    StreamController<AppEvent>.broadcast();

Timer? _orderStatusTimer;

/// Menyiarkan [OrderStatusChanged] dengan debounce. Satu aksi kasir biasanya
/// memicu event lokal DAN gema WebSocket hampir bersamaan; tanpa debounce,
/// setiap provider yang mendengarkan mengambil ulang data dua kali (dan di
/// jam ramai, ratusan perangkat per outlet melipatgandakan beban server).
void notifyOrderStatusChanged({bool immediate = false}) {
  _orderStatusTimer?.cancel();
  if (immediate) {
    if (!appEventBus.isClosed) appEventBus.add(OrderStatusChanged());
    return;
  }
  _orderStatusTimer = Timer(const Duration(milliseconds: 700), () {
    if (!appEventBus.isClosed) appEventBus.add(OrderStatusChanged());
  });
}
