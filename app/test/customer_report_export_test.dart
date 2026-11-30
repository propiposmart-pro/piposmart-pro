import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'export fetches all pages, preserves filters and rejects partial data',
    () async {
      var mode = 'complete';
      final requestedPages = <int>[];
      final client = MockClient((request) async {
        final params = request.url.queryParameters;
        expect(params['activity_status'], 'inactive');
        expect(params['start_date'], '2026-07-22');
        expect(params['end_date'], '2026-11-25');
        expect(params['limit'], '100');
        final page = int.parse(params['page']!);
        requestedPages.add(page);
        if (mode == 'failure' && page == 2) {
          return http.Response('{"message":"failure"}', 500);
        }
        Map<String, Object> item(int id) => {
          'id': '$id',
          'nama': 'Pelanggan $id',
          'no_hp': '08123$id',
          'total_order': 0,
          'total_nominal': 0,
        };
        final start = 3 + (page - 1) * 100;
        final stop = (start + 100).clamp(0, 268);
        return http.Response(
          jsonEncode({
            'data': {
              'podium': List.generate(3, item),
              'others': [for (var i = start; i < stop; i++) item(i)],
              'summary': {'total_customers': 268},
              'page': page,
              'has_more': mode == 'truncated' ? false : page < 3,
            },
          }),
          200,
        );
      });
      await http.runWithClient(() async {
        final provider = LaporanProvider();
        addTearDown(provider.dispose);
        Future<dynamic> export() => provider.fetchAllCustomerDetails(
          'test-token',
          startDate: '2026-07-22',
          endDate: '2026-11-25',
          activityStatus: 'inactive',
        );
        final rows = await export();
        expect(rows.length, 268);
        expect(rows.map((item) => item.id).toSet().length, 268);
        expect(rows.first.noHp, '081230');
        expect(requestedPages, [1, 2, 3]);
        mode = 'failure';
        await expectLater(export(), throwsException);
        mode = 'truncated';
        await expectLater(export(), throwsException);
        expect(provider.customerDetailData('inactive'), isNull);
      }, () => client);
    },
  );
}
