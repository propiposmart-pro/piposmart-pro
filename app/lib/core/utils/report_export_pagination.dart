/// Never treat a stopped or failed page request as a completed export.
Future<void> completeReportExportPages({
  required bool Function() hasMore,
  required int Function() rowCount,
  required Future<void> Function() loadMore,
  required String? Function() error,
  required bool Function() isBusy,
}) async {
  if (isBusy()) throw Exception('Data sedang dimuat. Silakan coba lagi.');
  if (error() != null) throw Exception(error());
  while (hasMore()) {
    final previousCount = rowCount();
    await loadMore();
    if (error() != null) throw Exception(error());
    if (hasMore() && rowCount() <= previousCount) {
      throw Exception('Data laporan belum lengkap. Silakan unduh ulang.');
    }
  }
}
