import 'package:flutter/foundation.dart';

/// Akses fitur per outlet berdasarkan paket membership.
///
/// Nama kelas dipertahankan karena dipakai banyak layar lewat
/// [isFeatureActive]. Daftar fitur diisi oleh [SubscriptionProvider]
/// (lihat `app_providers.dart`), termasuk saat trial (= fitur Pro).
class AddonProvider with ChangeNotifier {
  List<String>? _planFeatures;

  /// True bila status membership outlet sudah dimuat.
  bool get hasPlanFeatures => _planFeatures != null;

  void applyPlanFeatures(List<String>? features) {
    final changed = !listEquals(_planFeatures, features);
    _planFeatures = features == null ? null : List.unmodifiable(features);
    if (changed) Future.microtask(notifyListeners);
  }

  /// Apakah paket outlet aktif membuka fitur [link] (mis. `INVENTORY`).
  bool isFeatureActive(String link) => _planFeatures?.contains(link) ?? false;
}
