import 'package:flutter_test/flutter_test.dart';
import 'package:piposmart_pro/core/utils/report_export_pagination.dart';

void main() {
  test('completes every remaining page before returning', () async {
    var count = 20;
    var requests = 0;
    await completeReportExportPages(
      hasMore: () => count < 268,
      rowCount: () => count,
      loadMore: () async {
        requests++;
        count = (count + 20).clamp(0, 268);
      },
      error: () => null,
      isBusy: () => false,
    );
    expect(count, 268);
    expect(requests, 13);
  });
  test('a swallowed page error aborts instead of retrying forever', () async {
    String? error;
    var requests = 0;
    await expectLater(
      completeReportExportPages(
        hasMore: () => true,
        rowCount: () => 20,
        loadMore: () async {
          requests++;
          error = 'Gagal';
        },
        error: () => error,
        isBusy: () => false,
      ),
      throwsException,
    );
    expect(requests, 1);
  });
  test('no progress and busy loaders cannot produce partial exports', () async {
    for (final busy in [false, true]) {
      await expectLater(
        completeReportExportPages(
          hasMore: () => true,
          rowCount: () => 20,
          loadMore: () async {},
          error: () => null,
          isBusy: () => busy,
        ),
        throwsException,
      );
    }
  });
  test('allows an empty terminal page at an exact page boundary', () async {
    var hasMore = true;
    await completeReportExportPages(
      hasMore: () => hasMore,
      rowCount: () => 20,
      loadMore: () async {
        hasMore = false;
      },
      error: () => null,
      isBusy: () => false,
    );
  });
}
