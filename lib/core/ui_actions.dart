import 'package:flutter/material.dart';

import '../application/app_controller.dart';
import 'widgets.dart';

/// Runs a controller action and tells the user the honest state of the result.
/// Returns true when saved (synced OR safely queued locally).
Future<bool> runAction(
  BuildContext context,
  Future<SubmitOutcome> Function() action,
) async {
  final outcome = await action();
  if (!context.mounted) return outcome.ok;
  snack(
    context,
    outcome.userMessage,
    error: outcome.kind == SubmitKind.rejected,
  );
  return outcome.ok;
}
