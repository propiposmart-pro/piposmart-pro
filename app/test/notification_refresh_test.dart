import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:piposmart_pro/providers/notification_provider.dart';

void main() {
  test(
    'forced refresh queued during an older fetch loads the new notification',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 28082);
      final firstRequest = Completer<void>();
      final releaseFirst = Completer<void>();
      final paths = <String>[];
      final listener = server.listen((request) async {
        paths.add(request.uri.toString());
        if (paths.length == 1) {
          firstRequest.complete();
          await releaseFirst.future;
        }
        final fresh = paths.length > 1;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({
            'status': true,
            'data': fresh
                ? [
                    {
                      'id': 1,
                      'master_id': 'new',
                      'status': 0,
                      'content': {
                        'judul': 'New broadcast',
                        'pesan': 'New message',
                        'created_at': '2026-11-20T10:49:12+07:00',
                      },
                    },
                  ]
                : [],
          }),
        );
        await request.response.close();
      });
      final provider = NotificationProvider()..setToken('test-token');
      try {
        final pending = provider.fetchNotifications(force: true);
        await firstRequest.future.timeout(const Duration(seconds: 5));
        final refresh = provider.fetchNotifications(force: true);
        releaseFirst.complete();
        await Future.wait([pending, refresh]);
        expect(paths, ['/notifications?refresh=1', '/notifications?refresh=1']);
        expect(provider.notifications.single.judul, 'New broadcast');
        expect(provider.unreadCount, 1);
        provider.setToken(null);
        expect(provider.notifications, isEmpty);
      } finally {
        provider.dispose();
        await listener.cancel();
        await server.close(force: true);
      }
    },
    skip:
        const String.fromEnvironment('API_BASE_URL') !=
        'http://127.0.0.1:28082',
  );
}
