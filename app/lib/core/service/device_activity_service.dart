import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/api_client.dart';
import '../utils/auth_storage.dart';

/// Optional activity tracking. Failures must never prevent login or app usage.
class DeviceActivityService {
  static const _storage = FlutterSecureStorage();
  static final _sessionKey =
      'device_activity_session_v1:${Uri.parse(ApiClient.baseUrl).host}';
  static Future<String>? _installation;
  static Future<Map<String, String>>? _metadata;
  static Future<void>? _inflight;
  static final _observer = _DeviceActivityObserver();
  static Future<void>? _initialization;
  static bool _foreground = true;
  static bool _enabled = false;
  static bool _queued = false;
  static int _generation = 0;
  static String? _sessionId;
  static bool _newLogin = false;
  static Timer? _timer;

  static Future<String> installationId() =>
      _installation ??= _loadInstallation();

  static Future<String> _loadInstallation() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString('device_installation_uuid_v1');
    if (existing != null) return existing;
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final h = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    final id =
        '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
    await prefs.setString('device_installation_uuid_v1', id);
    return id;
  }

  static Future<Map<String, String>> _loadMetadata() async {
    final info = DeviceInfoPlugin();
    final package = await PackageInfo.fromPlatform();
    String model = '', os = '';
    if (Platform.isAndroid) {
      final d = await info.androidInfo;
      model = '${d.manufacturer} ${d.model}';
      os = 'Android ${d.version.release} (API ${d.version.sdkInt})';
    } else if (Platform.isIOS) {
      final d = await info.iosInfo;
      model = '${d.model} (${d.utsname.machine})';
      os = '${d.systemName} ${d.systemVersion}';
    }
    String limit(String value, int max) =>
        value.length > max ? value.substring(0, max) : value;
    return {
      'platform': Platform.isAndroid ? 'android' : 'ios',
      'device_model': limit(model, 120),
      'os_version': limit(os, 60),
      'app_version': limit('${package.version}+${package.buildNumber}', 32),
    };
  }

  static Future<void> bindToken(String token, {bool newSession = false}) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await (_initialization ??= _initialize());
      if (AuthStorage.token != token) return;
      _enabled = true;
      if (newSession) {
        _generation++;
        _sessionId = null;
        _newLogin = true;
        await _storage.delete(key: _sessionKey);
      }
      await report();
      _startTimer();
    } catch (e) {
      debugPrint('Device activity setup deferred: $e');
    }
  }

  static void _startTimer() {
    _timer?.cancel();
    if (_enabled && _foreground) {
      _timer = Timer.periodic(
        const Duration(minutes: 2),
        (_) => unawaited(report()),
      );
    }
  }

  static Future<void> _initialize() async {
    _sessionId = await _storage.read(key: _sessionKey);
    final previousInstallation = await _storage.read(
      key: '$_sessionKey:installation',
    );
    if (previousInstallation != await installationId()) {
      _sessionId = null;
      await _storage.delete(key: _sessionKey);
    }
    WidgetsBinding.instance.addObserver(_observer);
  }

  static Future<void> report() async {
    if (!_enabled || !_foreground || AuthStorage.token == null) return;
    if (_inflight != null) {
      _queued = true;
      return _inflight;
    }
    _inflight = _report();
    try {
      await _inflight;
    } finally {
      _inflight = null;
      if (_queued) {
        _queued = false;
        unawaited(report());
      }
    }
  }

  static Future<void> _report() async {
    final token = AuthStorage.token;
    final generation = _generation;
    try {
      final id = await installationId();
      final metadata = await (_metadata ??= _loadMetadata());
      String permission = 'unknown';
      try {
        final settings = await FirebaseMessaging.instance
            .getNotificationSettings();
        permission = switch (settings.authorizationStatus) {
          AuthorizationStatus.authorized => 'authorized',
          AuthorizationStatus.provisional => 'provisional',
          AuthorizationStatus.denied => 'denied',
          AuthorizationStatus.deniedPermanently => 'denied',
          AuthorizationStatus.notDetermined => 'not_determined',
        };
      } catch (_) {
        /* Device tracking does not depend on notification permission. */
      }
      if (!_enabled ||
          token != AuthStorage.token ||
          generation != _generation) {
        return;
      }
      final response = await ApiClient.post(
        '/auth/device-session',
        token: token,
        body: {
          ...metadata,
          'installation_id': id,
          'session_id': _sessionId ?? '',
          'notification_permission': permission,
          'new_login': _newLogin,
        },
      );
      if (!_enabled ||
          token != AuthStorage.token ||
          generation != _generation) {
        return;
      }
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final session = data['data']?['session_id'];
        if (data['status'] == true && session is String) {
          _sessionId = session;
          _newLogin = false;
          await _storage.write(key: _sessionKey, value: session);
          await _storage.write(key: '$_sessionKey:installation', value: id);
        }
      }
    } catch (e) {
      debugPrint('Device activity report deferred: $e');
    }
  }

  static Future<void> end() async {
    _timer?.cancel();
    try {
      await _inflight?.timeout(const Duration(seconds: 3));
    } catch (_) {
      /* Logout remains available offline. */
    }
    final token = AuthStorage.token;
    final id = _sessionId;
    _enabled = false;
    _queued = false;
    _generation++;
    _sessionId = null;
    try {
      await _storage.delete(key: _sessionKey);
      await _storage.delete(key: '$_sessionKey:installation');
      if (token != null && id != null) {
        await ApiClient.post(
          '/auth/device-session/end',
          token: token,
          body: {'session_id': id},
        ).timeout(const Duration(seconds: 3));
      }
    } catch (e) {
      debugPrint('Device logout report deferred: $e');
    }
  }
}

class _DeviceActivityObserver extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    DeviceActivityService._foreground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      unawaited(DeviceActivityService.report());
      DeviceActivityService._startTimer();
    } else {
      DeviceActivityService._timer?.cancel();
    }
  }
}
