import 'dart:developer' as developer;

import 'package:aegis/models/alert_model.dart';
import 'package:aegis/provider/alert_provider.dart';
import 'package:aegis/utils/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> endActiveAlert({
  required BuildContext context,
  required WidgetRef ref,
  required AlertModel alert,
  String? description,
}) async {
  final endingAlert = ref.read(isEndingAlertProvider.notifier);
  if (ref.read(isEndingAlertProvider)) return;
  final alertService = ref.read(alertServiceProvider);
  endingAlert.setEnding(true);

  try {
    final submittedCount = await alertService.endAlert(
      alert: alert,
      description: description,
    );

    if (!context.mounted) return;
    AppToast.success(
      'Alert ended. SMS submitted to $submittedCount contacts via your SIM.',
      context: context,
    );
  } on StateError {
    if (!context.mounted) return;
    AppToast.error(
      'Could not end the alert. Please try again.',
      context: context,
    );
  } catch (error, stackTrace) {
    developer.log(
      'Could not end the SOS alert.',
      error: error,
      stackTrace: stackTrace,
    );
    if (!context.mounted) return;
    AppToast.error('Could not send the end-alert message.', context: context);
  } finally {
    endingAlert.setEnding(false);
  }
}
