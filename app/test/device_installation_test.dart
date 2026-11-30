import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:piposmart_pro/core/service/device_activity_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'installation identity is a persisted random UUID, independent of push permission',
    () async {
      SharedPreferences.setMockInitialValues({});
      final id = await DeviceActivityService.installationId();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(id),
        isTrue,
      );
      expect(await DeviceActivityService.installationId(), id);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('device_installation_uuid_v1'), id);
      // No Firebase initialization or notification permission is needed for identity.
    },
  );
}
