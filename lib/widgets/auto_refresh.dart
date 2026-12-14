import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/aircraft_controller.dart';
import 'refresh_feedback.dart';

/// Refreshes the aircraft data every [interval] while the app is visible.
///
/// Wraps the start screen. That route stays alive underneath the list and
/// detail screens, so the timer keeps running while they are open.
///
/// The timer lives in a widget, not in [AircraftController], because it
/// needs a BuildContext for the failure SnackBar and because pausing it
/// depends on the app's lifecycle, which is UI-side.
class AutoRefresh extends StatefulWidget {
  const AutoRefresh({
    super.key,
    required this.child,
    this.interval = const Duration(seconds: 60),
  });

  final Widget child;

  /// 60 s: adsb.lol allows 500 requests per day without an API key, and
  /// 20 s would use that up in under three hours.
  final Duration interval;

  @override
  State<AutoRefresh> createState() => _AutoRefreshState();
}

class _AutoRefreshState extends State<AutoRefresh> {
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // onHide/onShow: the app went to the background / came back. (Unlike
    // onPause/onResume, these don't fire when the notification shade is
    // merely pulled down over the app.)
    _lifecycle = AppLifecycleListener(onHide: _stopTimer, onShow: _onShow);
    _startTimer();
  }

  @override
  void dispose() {
    _stopTimer();
    _lifecycle.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      widget.interval,
      (_) => refreshWithFeedback(context, manual: false),
    );
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _onShow() {
    // Back from the background: if the data is older than one interval,
    // update it right away instead of waiting for the next tick.
    final updatedAt = context.read<AircraftController>().lastUpdated;
    if (updatedAt != null &&
        DateTime.now().difference(updatedAt) >= widget.interval) {
      refreshWithFeedback(context, manual: false);
    }
    _startTimer();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
