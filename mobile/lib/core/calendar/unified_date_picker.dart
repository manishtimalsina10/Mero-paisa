import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_providers.dart';
import 'bs_date_picker.dart';

/// Shows the BS picker when the signed-in user's calendar preference is BS,
/// otherwise the standard Gregorian [showDatePicker] -- both return a plain
/// AD [DateTime], so every call site is agnostic to which one ran.
Future<DateTime?> pickDate(
  BuildContext context,
  WidgetRef ref, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final useBs = ref.read(authControllerProvider).user?.preferredCalendar == 'BS';
  if (useBs) {
    return showBsDatePicker(context, initialDate: initialDate, firstDate: firstDate, lastDate: lastDate);
  }
  return showDatePicker(context: context, initialDate: initialDate, firstDate: firstDate, lastDate: lastDate);
}
