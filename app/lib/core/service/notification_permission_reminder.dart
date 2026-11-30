import 'package:shared_preferences/shared_preferences.dart';

/// Permission belongs to the device installation, not to an outlet/account.
class NotificationPermissionReminder {
  static const cooldown = Duration(days: 7);
  static const _lastPromptKey = 'notification_permission_last_prompt_v1';
  static const _requestedKey = 'notification_permission_requested_v1';

  static Future<bool> shouldPrompt({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_lastPromptKey);
    if (value == null) return true;
    final current = now ?? DateTime.now();
    final previous = DateTime.fromMillisecondsSinceEpoch(value);
    return previous.isAfter(current) ||
        current.difference(previous) >= cooldown;
  }

  static Future<void> recordPrompt({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _lastPromptKey,
      (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  static Future<bool> hasRequested() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_requestedKey) ?? false;
  }

  static Future<void> recordRequest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_requestedKey, true);
  }
}
