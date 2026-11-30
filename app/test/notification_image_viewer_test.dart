import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/shared/widgets/tappable_notification_image.dart';

void main() {
  testWidgets('notification image opens a zoomable route and closes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TappableNotificationImage(
            imageUrl: '',
            child: SizedBox(
              width: 300,
              height: 150,
              child: ColoredBox(color: Colors.orange),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TappableNotificationImage));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationImageViewer), findsOneWidget);
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.maxScale, 5);
    expect(
      tester
          .widget<AppCachedNetworkImage>(find.byType(AppCachedNetworkImage))
          .fit,
      BoxFit.contain,
    );
    expect(
      find.text('Gambar gagal dimuat. Tutup dan coba kembali.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Tutup gambar'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationImageViewer), findsNothing);
  });

  testWidgets('selection mode lets the parent handle the image tap', (
    tester,
  ) async {
    var selected = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GestureDetector(
            onTap: () => selected = true,
            child: const TappableNotificationImage(
              imageUrl: '',
              enabled: false,
              child: SizedBox(
                width: 300,
                height: 150,
                child: ColoredBox(color: Colors.orange),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TappableNotificationImage));
    await tester.pumpAndSettle();
    expect(selected, isTrue);
    expect(find.byType(NotificationImageViewer), findsNothing);
  });
}
