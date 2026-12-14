import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../formatting.dart';
import '../state/aircraft_controller.dart';

/// Refreshes the data and tells the user in a SnackBar if it failed (the
/// old data is still shown) or if a manual refresh came too soon.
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

  final outcome = await controller.refresh(manual: manual);
  final updatedAt = controller.lastUpdated;
  final dataAge = updatedAt == null
      ? null
      : DateTime.now().difference(updatedAt);

  final message = switch (outcome) {
    RefreshDone() => null,
    // The 10 s limit counts from the last *request*. If that request
    // failed, the data may be much older than 10 s, and "up to date" would
    // be untrue.
    RefreshTooSoon() =>
      dataAge != null && dataAge <= AircraftController.manualRefreshInterval
          ? 'Already up to date (updated ${formatAgo(dataAge)}).'
          : 'Please wait a few seconds before refreshing again.',
    RefreshFailed(:final message) =>
      dataAge == null
          ? "Couldn't update.\n$message"
          : "Couldn't update – showing data from ${formatAgo(dataAge)}."
                '\n$message',
  };
  if (message == null) return;

  messenger
    ..hideCurrentSnackBar() // don't queue up one per failed auto-refresh
    ..showSnackBar(SnackBar(content: Text(message)));
}
