import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:piposmart_pro/core/service/notification_permission_reminder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'reminder cooldown lasts seven days and survives a new session',
    () async {
      final now = DateTime.utc(2026, 11, 20, 10);
      expect(
        await NotificationPermissionReminder.shouldPrompt(now: now),
        isTrue,
      );
      await NotificationPermissionReminder.recordPrompt(now: now);
      await NotificationPermissionReminder.recordRequest();
      final prefs = await SharedPreferences.getInstance();
      final saved = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
      SharedPreferences.setMockInitialValues(saved);
      expect(await NotificationPermissionReminder.hasRequested(), isTrue);
      expect(
        await NotificationPermissionReminder.shouldPrompt(
          now: now.add(const Duration(days: 6, hours: 23)),
        ),
        isFalse,
      );
      expect(
        await NotificationPermissionReminder.shouldPrompt(
          now: now.add(const Duration(days: 7)),
        ),
        isTrue,
      );
    },
  );

  test(
    'device clock moving backwards does not block reminders forever',
    () async {
      final now = DateTime.utc(2026, 11, 20);
      await NotificationPermissionReminder.recordPrompt(
        now: now.add(const Duration(days: 30)),
      );
      expect(
        await NotificationPermissionReminder.shouldPrompt(now: now),
        isTrue,
      );
    },
  );
}
