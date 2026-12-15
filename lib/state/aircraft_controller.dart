import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/aircraft_repository.dart';
import '../data/aircraft_types.dart';
import '../data/api_exception.dart';
import '../data/followed_storage.dart';
import '../models/aircraft.dart';

/// The three states a load can be in.
///
/// A `sealed` class works like a Rust enum with data / Kotlin sealed class:
/// the compiler knows every subclass, so a `switch` over a [LoadState] must
/// handle all of them or it won't compile.
sealed class LoadState {
  const LoadState();
}

final class Loading extends LoadState {
  const Loading();
}

final class Loaded extends LoadState {
  const Loaded(this.aircraft, this.updatedAt);
  final List<Aircraft> aircraft;

  /// When this data arrived (device clock). Shown as "Updated X s ago".
  final DateTime updatedAt;
}

final class LoadFailed extends LoadState {
  const LoadFailed(this.message);
  final String message;
}

/// What happened when [AircraftController.refresh] was called, so the UI
/// knows what (if anything) to tell the user.
sealed class RefreshOutcome {
  const RefreshOutcome();
}

/// Updated, or skipped for a reason not worth mentioning (a request was
/// already running, or an automatic refresh during a Retry-After pause).
final class RefreshDone extends RefreshOutcome {
  const RefreshDone();
}

/// A manual refresh within 10 s of the previous request: nothing was sent.
final class RefreshTooSoon extends RefreshOutcome {
  const RefreshTooSoon();
}

/// The refresh failed; the old data is still shown.
final class RefreshFailed extends RefreshOutcome {
  const RefreshFailed(this.message);
  final String message;
}

/// All app state in one place. Screens read it with `context.watch` and call
/// its methods to change it; every change ends with [notifyListeners], which
/// makes the watching widgets rebuild (comparable to a Compose ViewModel
/// exposing state that recomposes the UI).
class AircraftController extends ChangeNotifier {
  /// [clock] returns the current time. Tests pass a fake clock so they can
  /// "wait" 10 seconds without actually waiting.
  ///
  /// `followedStorage` keeps followed aircraft between launches. Null means
  /// "don't persist", which most tests use. (`this._followedStorage` in the
  /// braces is a newer Dart feature: callers still write the name without
  /// the underscore, `followedStorage: ...`.)
  AircraftController(
    this._repository, {
    DateTime Function()? clock,
    this._followedStorage,
  }) : _now = clock ?? DateTime.now;

  final AircraftRepository _repository;
  final FollowedStorage? _followedStorage;
  final DateTime Function() _now;

  /// A manual refresh (button, pull-to-refresh) sooner than this after the
  /// previous request does nothing, to save the free API quota.
  static const manualRefreshInterval = Duration(seconds: 10);

  /// How long to pause after a 429 if the server didn't send Retry-After.
  static const defaultRetryAfter = Duration(minutes: 1);

  LoadState _state = const Loading();

  /// True while a request is in flight. Checked by both [load] and
  /// [refresh], so two requests can never run at the same time.
  bool _isFetching = false;
  DateTime? _lastRequestAt;

  /// After a 429, no refresh request is sent before this time.
  DateTime? _retryNotBefore;

  String _searchQuery = '';
  final Set<AircraftCategory> _selectedCategories = {};
  bool _followingOnly = false;
  final Set<String> _followedHexes = {};

  LoadState get state => _state;

  /// True while a background refresh runs (data stays visible meanwhile).
  bool get isRefreshing => _isFetching && _state is Loaded;

  /// When the shown data arrived, or null if nothing is loaded.
  DateTime? get lastUpdated => switch (_state) {
    Loaded(:final updatedAt) => updatedAt,
    Loading() || LoadFailed() => null,
  };

  String get searchQuery => _searchQuery;
  bool get followingOnly => _followingOnly;

  /// Read-only views so screens can't modify the sets behind our back
  /// (which would skip notifyListeners).
  Set<AircraftCategory> get selectedCategories =>
      Set.unmodifiable(_selectedCategories);

  bool isFollowed(String hex) => _followedHexes.contains(hex);

  /// Whether the user follows at least one aircraft, visible now or not.
  bool get followsAny => _followedHexes.isNotEmpty;

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategories.isNotEmpty ||
      _followingOnly;

  /// All loaded aircraft (empty while loading or after an error).
  List<Aircraft> get allAircraft => switch (_state) {
    Loaded(:final aircraft) => aircraft,
    Loading() || LoadFailed() => const [],
  };

  /// The aircraft with this [hex], ignoring filters, or null if it is not in
  /// the current data (e.g. it stopped broadcasting).
  Aircraft? findByHex(String hex) {
    for (final aircraft in allAircraft) {
      if (aircraft.hex == hex) return aircraft;
    }
    return null;
  }

  /// The aircraft that pass the current search and filters.
  /// Both the map and the list use this, so they always agree.
  ///
  /// Computed on every call rather than cached: with tens or a few hundred
  /// aircraft this is cheap and avoids keeping a cache in sync.
  List<Aircraft> get filteredAircraft {
    final query = _searchQuery.trim().toLowerCase();
    return allAircraft.where((a) {
      if (_followingOnly && !_followedHexes.contains(a.hex)) return false;
      // No category selected means "all categories".
      if (_selectedCategories.isNotEmpty &&
          !_selectedCategories.contains(a.category)) {
        return false;
      }
      if (query.isEmpty) return true;
      return [
        a.callsign,
        a.registration,
        a.typeCode,
      ].any((field) => field != null && field.toLowerCase().contains(query));
    }).toList();
  }

  /// First load, and "Try again" after an error: shows the full-screen
  /// spinner, then the data or the full-screen error.
  ///
  /// Always sends a request (even during a Retry-After pause), because the
  /// user explicitly asked for it and has nothing else to look at.
  Future<void> load() async {
    if (_isFetching) return;
    _state = const Loading();
    notifyListeners();
    try {
      final aircraft = await _fetch();
      _state = Loaded(aircraft, _now());
    } on ApiException catch (e) {
      // Already a user-friendly message from the repository.
      _state = LoadFailed(e.message);
    } catch (e) {
      // Anything else is a bug, but a failed load must still show the error
      // view, not crash.
      debugPrint('Unexpected load error: $e');
      _state = const LoadFailed('Something went wrong while loading aircraft.');
    }
    notifyListeners();
  }

  /// Updates data that is already shown, without the spinner.
  ///
  /// Never switches to the full-screen error: on failure the old data stays
  /// in place and the returned [RefreshFailed] tells the caller what to show
  /// in a SnackBar.
  ///
  /// Does nothing unless data is shown: before the first successful load
  /// the full-screen error with its "Try again" button ([load]) is in charge.
  Future<RefreshOutcome> refresh({bool manual = false}) async {
    if (_state is! Loaded || _isFetching) return const RefreshDone();

    final now = _now();
    final retryNotBefore = _retryNotBefore;
    if (retryNotBefore != null && now.isBefore(retryNotBefore)) {
      // Automatic refreshes wait silently; a manual one says why nothing
      // happens. +1 so we never say "0 s".
      final seconds = retryNotBefore.difference(now).inSeconds + 1;
      return manual
          ? RefreshFailed('Request limit reached. Try again in $seconds s.')
          : const RefreshDone();
    }
    final lastRequest = _lastRequestAt;
    if (manual &&
        lastRequest != null &&
        now.difference(lastRequest) < manualRefreshInterval) {
      return const RefreshTooSoon(); // no request: saves the API quota
    }

    final request = _fetch(); // sets _isFetching before the first await
    notifyListeners(); // lets the UI show a small "refreshing" indicator
    try {
      _state = Loaded(await request, _now());
      return const RefreshDone();
    } on ApiException catch (e) {
      return RefreshFailed(e.message);
    } catch (e) {
      debugPrint('Unexpected refresh error: $e');
      return const RefreshFailed('Something went wrong.');
    } finally {
      notifyListeners();
    }
  }

  /// The one place that calls the repository. Keeps the bookkeeping shared
  /// by [load] and [refresh]: the in-flight flag and the Retry-After pause.
  Future<List<Aircraft>> _fetch() async {
    _isFetching = true;
    _lastRequestAt = _now();
    try {
      return await _repository.fetchMilitaryAircraft();
    } on RateLimitException catch (e) {
      _retryNotBefore = _now().add(e.retryAfter ?? defaultRetryAfter);
      rethrow;
    } finally {
      _isFetching = false;
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void toggleCategory(AircraftCategory category) {
    // Set.remove returns false if the element wasn't there.
    if (!_selectedCategories.remove(category)) {
      _selectedCategories.add(category);
    }
    notifyListeners();
  }

  void setFollowingOnly(bool value) {
    _followingOnly = value;
    notifyListeners();
  }

  /// Loads the followed aircraft saved by the previous app session. Called
  /// once at startup, next to [load].
  Future<void> restoreFollowed() async {
    final storage = _followedStorage;
    if (storage == null) return;
    try {
      // addAll (not replace): keeps anything followed in the split second
      // before loading finished.
      _followedHexes.addAll(await storage.load());
      notifyListeners();
    } catch (e) {
      // Unreadable storage must not stop the app; start with none followed.
      debugPrint('Could not load followed aircraft: $e');
    }
  }

  void toggleFollow(String hex) {
    if (!_followedHexes.remove(hex)) {
      _followedHexes.add(hex);
    }
    notifyListeners();
    // Save in the background: the star changes immediately and doesn't
    // wait for the disk. `unawaited` says that not waiting is deliberate.
    unawaited(_saveFollowed());
  }

  Future<void> _saveFollowed() async {
    try {
      // A copy, so later toggles can't change the set while it is saved.
      await _followedStorage?.save(Set.of(_followedHexes));
    } catch (e) {
      debugPrint('Could not save followed aircraft: $e');
    }
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategories.clear();
    _followingOnly = false;
    notifyListeners();
  }
}
