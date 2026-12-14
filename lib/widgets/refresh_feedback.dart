import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../formatting.dart';
import '../state/aircraft_controller.dart';

/// Refreshes the data and, if that fails, tells the user in a SnackBar that
/// the old data is still shown.
///
/// Used by the refresh button, pull-to-refresh and the auto-refresh timer,
/// so the message looks the same no matter what triggered the refresh.
Future<void> refreshWithFeedback(
  BuildContext context, {
  required bool manual,
}) async {
  // Look these up *before* the await: after it, this widget may already be
  // gone and its context must not be used any more.
  final controller = context.read<AircraftController>();
  final messenger = ScaffoldMessenger.of(context);

  final error = await controller.refresh(manual: manual);
  if (error == null) return;

  final updatedAt = controller.lastUpdated;
  final age = updatedAt == null
      ? ''
      : ' – showing data from ${formatAgo(DateTime.now().difference(updatedAt))}';
  messenger
    ..hideCurrentSnackBar() // don't queue up one per failed auto-refresh
    ..showSnackBar(SnackBar(content: Text("Couldn't update$age.\n$error")));
}
