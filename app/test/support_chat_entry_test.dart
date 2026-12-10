import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:piposmart_pro/screens/settings/support_chat_screen.dart';

void main() {
  testWidgets(
    'finished chat opens a summary and keeps actions above Android navigation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);

      final thread = {'id': 1, 'closed': true, 'last_message_id': 2};
      final client = MockClient((request) async {
        final path = request.url.path;
        final payload = path.endsWith('/messages')
            ? {
                'conversation': thread,
                'messages': [
                  {
                    'id': 2,
                    'body': 'Pesan terakhir',
                    'created_at': '2026-12-10T09:00:00+07:00',
                  },
                  {
                    'id': 1,
                    'body': 'Pesan lama',
                    'created_at': '2026-12-10T08:00:00+07:00',
                  },
                ],
              }
            : [thread];
        return http.Response(jsonEncode(payload), 200);
      });

      await http.runWithClient(() async {
        tester.view.padding = const FakeViewPadding(bottom: 24);
        tester.view.viewPadding = const FakeViewPadding(bottom: 24);
        await tester.pumpWidget(const MaterialApp(home: SupportChatScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Percakapan terakhir'), findsOneWidget);
        expect(find.text('Pesan lama'), findsNothing);

        final reopen = find.widgetWithText(FilledButton, 'Buka kembali');
        final newChat = find.byTooltip('Chat baru');
        expect(reopen, findsNothing);
        expect(newChat, findsOneWidget);
        expect(tester.getCenter(newChat).dx, greaterThan(320));
        for (final inset in [24.0, 48.0]) {
          tester.view.padding = FakeViewPadding(bottom: inset);
          tester.view.viewPadding = FakeViewPadding(bottom: inset);
          await tester.pumpAndSettle();
          expect(
            tester.getBottomLeft(newChat).dy,
            lessThanOrEqualTo(844 - inset),
          );
        }

        await tester.tap(find.text('Percakapan terakhir'));
        await tester.pumpAndSettle();
        expect(find.text('Pesan lama'), findsOneWidget);
        expect(reopen, findsOneWidget);
        expect(newChat, findsNothing);
        expect(tester.getCenter(find.text('Pesan lama')).dy, lessThan(250));
        expect(tester.getBottomLeft(reopen).dy, lessThanOrEqualTo(844 - 48));
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(newChat, findsOneWidget);
        await tester.tap(newChat);
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );
}
