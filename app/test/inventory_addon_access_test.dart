import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('HTTP 402 event changes Inventory into addon-required state', () async {
    final provider = InventoryProvider();
    addTearDown(provider.dispose);

    appEventBus.add(
      AddonAccessRequired(
        feature: 'INVENTORY',
        message: 'Add-on Inventory diperlukan.',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(provider.addonRequired, isTrue);
    expect(provider.error, 'Add-on Inventory diperlukan.');
    expect(provider.isLoading, isFalse);
  });

  test('unrelated addon requirement does not lock Inventory', () async {
    final provider = InventoryProvider();
    addTearDown(provider.dispose);

    appEventBus.add(
      AddonAccessRequired(
        feature: 'PAYROLL',
        message: 'Add-on Payroll diperlukan.',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(provider.addonRequired, isFalse);
  });

  test('outlet switch clears authoritative Inventory lock', () async {
    final provider = InventoryProvider();
    addTearDown(provider.dispose);

    appEventBus.add(
      AddonAccessRequired(
        feature: 'INVENTORY',
        message: 'Add-on Inventory diperlukan.',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(provider.addonRequired, isTrue);

    appEventBus.add(OutletSwitched());
    await Future<void>.delayed(Duration.zero);

    expect(provider.addonRequired, isFalse);
    expect(provider.hasLoaded, isFalse);
  });

  test('addon list refresh from server clears stale Inventory lock', () async {
    final provider = InventoryProvider();
    addTearDown(provider.dispose);

    appEventBus.add(
      AddonAccessRequired(feature: 'INVENTORY', message: 'Add-on diperlukan.'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(provider.addonRequired, isTrue);

    appEventBus.add(AddonEntitlementsRefreshed());
    await Future<void>.delayed(Duration.zero);

    expect(provider.addonRequired, isFalse);
    expect(provider.hasLoaded, isFalse);
    expect(provider.error, isNull);
  });

  test('logout resets Inventory lock and data', () async {
    final provider = InventoryProvider();
    addTearDown(provider.dispose);

    appEventBus.add(
      AddonAccessRequired(feature: 'INVENTORY', message: 'Add-on diperlukan.'),
    );
    await Future<void>.delayed(Duration.zero);

    appEventBus.add(UserLoggedOut());
    await Future<void>.delayed(Duration.zero);

    expect(provider.addonRequired, isFalse);
    expect(provider.items, isEmpty);
    expect(provider.error, isNull);
  });
}
