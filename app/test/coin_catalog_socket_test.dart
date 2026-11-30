import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core/events/app_events.dart';
import '../lib/core/service/socket_service.dart';

void main() {
  test(
    'catalog websocket event refreshes data without a system notification',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 28081);
      final service = SocketService();
      final events = <AppEvent>[];
      final connected = Completer<void>();
      final changed = Completer<void>();
      final subscription = appEventBus.stream.listen((event) {
        events.add(event);
        if (event is SocketStatusChanged &&
            event.isConnected &&
            !connected.isCompleted)
          connected.complete();
        if (event is CoinCatalogChanged && !changed.isCompleted)
          changed.complete();
      });
      final client = Completer<WebSocket>();
      final requests = server.listen((request) async {
        final socket = await WebSocketTransformer.upgrade(request);
        client.complete(socket);
      });
      try {
        service.connect('catalog-test');
        await connected.future.timeout(const Duration(seconds: 5));
        // A successful handshake must be reported even before any server message.
        expect(
          events.whereType<SocketStatusChanged>().any((e) => e.isConnected),
          isTrue,
        );
        final socket = await client.future;
        socket.add(jsonEncode({'type': 'COIN_CATALOG_UPDATED'}));
        await changed.future.timeout(const Duration(seconds: 5));
        expect(events.whereType<CoinCatalogChanged>().length, 1);
        expect(events.whereType<SystemNotificationReceived>(), isEmpty);
        service.disconnect();
        await socket.close();
      } finally {
        service.disconnect();
        await subscription.cancel();
        await requests.cancel();
        await server.close(force: true);
      }
    },
    skip: const String.fromEnvironment('WS_BASE_URL') != 'ws://127.0.0.1:28081',
  );
}
