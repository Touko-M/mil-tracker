import '../state/aircraft_controller.dart';

/// Text for "the filters hide everything", shared by the map and the list.
///
/// The "Following" filter gets its own messages: without them a new user who
/// follows nothing only saw [fallback] and no hint on how to follow.
String emptyFilterMessage(
  AircraftController controller, {
  required String fallback,
}) {
  if (!controller.followingOnly) return fallback;
  if (!controller.followsAny) {
    return "You're not following any aircraft yet. "
        'Open an aircraft and tap the star to follow it.';
  }
  if (!controller.allAircraft.any((a) => controller.isFollowed(a.hex))) {
    return 'None of the aircraft you follow are broadcasting right now.';
  }
  return fallback; // some are there, but another filter hides them
}
