import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/providers/deposit_report_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'report exports abort failed later pages; deposits pass 10000 rows',
    () async {
      SharedPreferences.setMockInitialValues({});
      var failedRequests = 0;
      var depositTruncated = false;
      var expenseTruncated = false;
      final client = MockClient((request) async {
        final path = request.url.path;
        final page = int.tryParse(request.url.queryParameters['page'] ?? '1')!;
        if (path.endsWith('/report-expense/detail')) {
          final start = (page - 1) * 100;
          final end = expenseTruncated ? 1 : (start + 100).clamp(0, 201);
          return http.Response(
            jsonEncode({
              'data': {
                'total': 201,
                'data': [
                  for (var i = start; i < end; i++) {'id': '$i'},
                ],
              },
            }),
            200,
          );
        }
        if (path.endsWith('/report-deposit')) {
          final start = (page - 1) * 100;
          final end = depositTruncated ? 1 : (start + 100).clamp(0, 10001);
          return http.Response(
            jsonEncode({
              'data': {
                'header': {'total_entries': 10001},
                'data': [
                  for (var i = start; i < end; i++) {'id': '$i'},
                ],
              },
            }),
            200,
          );
        }
        if (page > 1) {
          failedRequests++;
          return http.Response('{"message":"page failed"}', 500);
        }
        if (path.endsWith('/methods')) {
          return http.Response('{"data":[]}', 200);
        }
        if (path.endsWith('/report-customer/top')) {
          return http.Response(
            jsonEncode({
              'data': {
                'podium': [
                  for (var i = 0; i < 3; i++) {'id': '$i'},
                ],
                'others': [
                  for (var i = 3; i < 18; i++) {'id': '$i'},
                ],
                'summary': {'total_customers': 40},
                'page': 1,
                'has_more': true,
              },
            }),
            200,
          );
        }
        final rows = List.generate(
          20,
          (i) => {'id': '$i', 'tanggal': '2026-11-25'},
        );
        return http.Response(
          jsonEncode({
            'data': {
              'data': rows,
              'list': rows,
              'has_more': true,
              'belum_jatuh_tempo': rows,
              'jatuhTempo': [],
              'header': {},
              'total': 40,
            },
          }),
          200,
        );
      });
      await http.runWithClient(() async {
        for (final report in [
          'omset',
          'piutang',
          'layanan',
          'transaksi',
          'pendapatan',
          'top-pelanggan',
        ]) {
          final p = LaporanProvider();
          try {
            switch (report) {
              case 'omset':
                await p.fetchOmsetReport(
                  'test',
                  startDate: '2026-11-01',
                  endDate: '2026-11-25',
                );
              case 'piutang':
                await p.fetchPiutangReport(
                  'test',
                  startDate: '2026-11-01',
                  endDate: '2026-11-25',
                );
              case 'layanan':
                await p.fetchTransaksiPerLayanan(
                  'test',
                  startDate: '2026-11-01',
                  endDate: '2026-11-25',
                );
              case 'transaksi':
                await p.fetchAllTransactions(
                  'test',
                  startDate: '2026-11-01',
                  endDate: '2026-11-25',
                );
              case 'pendapatan':
                await p.fetchIncomeReport(
                  'test',
                  startDate: '2026-11-01',
                  endDate: '2026-11-25',
                );
              case 'top-pelanggan':
                await p.fetchCustomerGrowthReport(
                  'test',
                  startDate: '2026-11-01',
                  endDate: '2026-11-25',
                );
            }
            final previous = failedRequests;
            await expectLater(
              p.completeExportPages(report, token: 'test'),
              throwsException,
            );
            expect(failedRequests, previous + 1, reason: report);
          } finally {
            p.dispose();
          }
        }
        final deposits = DepositReportProvider();
        addTearDown(deposits.dispose);
        Future<dynamic> export() => deposits.fetchAllForExport(
          startDate: DateTime(2026, 11),
          endDate: DateTime(2026, 11, 25),
        );
        final result = await export();
        expect(result.entries.length, 10001);
        expect(result.header.totalEntries, 10001);
        depositTruncated = true;
        await expectLater(export(), throwsException);
        final expenses = LaporanProvider();
        addTearDown(expenses.dispose);
        Future<dynamic> exportExpenses() => expenses.fetchAllExpenseDetails(
          'test',
          startDate: '2026-11-01',
          endDate: '2026-11-25',
        );
        expect((await exportExpenses()).length, 201);
        expenseTruncated = true;
        await expectLater(exportExpenses(), throwsException);
      }, () => client);
    },
  );
}
