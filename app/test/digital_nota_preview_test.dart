import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:piposmart_pro/shared/widgets/nota_preview_widget.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  testWidgets('digital nota keeps paid status visible for completed orders', (
    tester,
  ) async {
    const snapshot = {
      'tr_id': 'TRX/001',
      'tr_total': 15000,
      'tr_status_pembayaran': 'Lunas',
      'tr_status_order': 'Selesai',
      'nota_token': 'test-token',
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NotaPreviewWidget(
              snapshot: snapshot,
              customer: null,
              digital: true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('CUCIAN SUDAH SELESAI'), findsOneWidget);
    expect(find.text('LUNAS'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });
}
