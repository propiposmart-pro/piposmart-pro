import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/providers/subscription_provider.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

const subscriptionExpiredMessage =
    'Fitur ini belum bisa dipakai karena masa langganan sudah berakhir. Perpanjang paket kapan saja untuk melanjutkan.';

bool blockIfSubscriptionExpired(BuildContext context) {
  final access = context.read<SubscriptionProvider>().access;
  if (access == null || !access.isExpired) return false;
  CustomToast.show(context, message: subscriptionExpiredMessage, isError: true);
  return true;
}
