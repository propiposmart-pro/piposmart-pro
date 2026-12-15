import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:piposmart_pro/screens/settings/support_chat_screen.dart';

void main() {
  testWidgets(
    'opening chat starts a session and keeps the composer above Android navigation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);

      final requests = <String>[];
      final thread = {'id': 7, 'closed': false, 'last_message_id': 1};
      final client = MockClient((request) async {
        final path = request.url.path;
        requests.add('${request.method} $path');
        if (path.endsWith('/support-chat/start')) {
          return http.Response(jsonEncode({'conversation_id': 7}), 200);
        }
        if (path.endsWith('/support-chat/7/messages')) {
          return http.Response(
            jsonEncode({
              'conversation': thread,
              'messages': [
                {
                  'id': 1,
                  'body': 'Halo, ada yang bisa kami bantu?',
                  'created_at': '2026-12-10T09:00:00+07:00',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({}), 200);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: SupportChatScreen()));
        await tester.pumpAndSettle();

        expect(requests, contains('POST /api/v1/support-chat/start'));
        expect(find.text('Halo, ada yang bisa kami bantu?'), findsOneWidget);
        final composer = find.byType(TextField);
        expect(composer, findsOneWidget);

        for (final inset in [24.0, 48.0]) {
          tester.view.padding = FakeViewPadding(bottom: inset);
          tester.view.viewPadding = FakeViewPadding(bottom: inset);
          await tester.pumpAndSettle();
          expect(
            tester.getBottomLeft(composer).dy,
            lessThanOrEqualTo(844 - inset),
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );
}
