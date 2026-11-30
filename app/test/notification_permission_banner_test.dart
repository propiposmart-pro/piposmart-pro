import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piposmart_pro/shared/widgets/notification_permission_banner.dart';

void main() {
  testWidgets(
    'permission banner fits a narrow screen and has a manual action',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
              child: NotificationPermissionBanner(onEnable: () => taps++),
            ),
          ),
        ),
      );
      expect(find.text('Notifikasi perangkat belum aktif'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Aktifkan'));
      expect(taps, 1);
    },
  );

  testWidgets('permission banner prevents repeated requests while busy', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NotificationPermissionBanner(
            onEnable: () => taps++,
            isBusy: true,
          ),
        ),
      ),
    );
    expect(
      tester.widget<TextButton>(find.byType(TextButton)).onPressed,
      isNull,
    );
    expect(taps, 0);
  });
}
