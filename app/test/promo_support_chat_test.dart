import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:piposmart_pro/data/models/notif_model.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/screens/home/notification_detail_screen.dart';
import 'package:piposmart_pro/screens/settings/support_chat_screen.dart';
import 'package:provider/provider.dart';

class _TestAuth extends AuthProvider {
  _TestAuth(this.actorType);

  @override
  final String actorType;
}

Widget _detail(String actor, String category, {bool withAction = false}) {
  return ChangeNotifierProvider<AuthProvider>(
    create: (_) => _TestAuth(actor),
    child: MaterialApp(
      home: NotificationDetailScreen(
        notif: NotifModel(
          id: 5,
          masterId: 'promo-dev-5',
          judul: 'Promo Desember',
          pesan: 'Diskon untuk akun terpilih.',
          kategori: category,
          status: 1,
          createdAt: DateTime(2026, 12, 10),
          ctaLabel: withAction ? 'Lihat penawaran' : null,
          payload: withAction ? {'target': 'membership'} : const {},
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('owner can open a promo chat draft alongside the original CTA', (
    tester,
  ) async {
    await tester.pumpWidget(_detail('user', ' promo ', withAction: true));
    expect(find.text('Lihat penawaran'), findsOneWidget);
    await tester.tap(find.text('Tanya promo ini'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final chat = tester.widget<SupportChatScreen>(
      find.byType(SupportChatScreen),
    );
    expect(chat.initialDraft, contains('Promo Desember'));
    expect(chat.initialDraft, contains('promo-dev-5'));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('promo CTA stays hidden for staff and non-promo notifications', (
    tester,
  ) async {
    await tester.pumpWidget(_detail('pegawai', 'PROMO'));
    expect(find.text('Tanya promo ini'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_detail('user', 'INFO'));
    expect(find.text('Tanya promo ini'), findsNothing);
    expect(find.text('Selesai'), findsOneWidget);
  });
}
