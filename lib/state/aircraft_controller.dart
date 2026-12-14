import 'package:flutter/foundation.dart';

import '../data/aircraft_repository.dart';
import '../data/aircraft_types.dart';
import '../data/api_exception.dart';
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
  const Loaded(this.aircraft);
  final List<Aircraft> aircraft;
}

final class LoadFailed extends LoadState {
  const LoadFailed(this.message);
  final String message;
}

/// All app state in one place. Screens read it with `context.watch` and call
/// its methods to change it; every change ends with [notifyListeners], which
/// makes the watching widgets rebuild (comparable to a Compose ViewModel
/// exposing state that recomposes the UI).
class AircraftController extends ChangeNotifier {
  AircraftController(this._repository);

  final AircraftRepository _repository;

  LoadState _state = const Loading();
  String _searchQuery = '';
  final Set<AircraftCategory> _selectedCategories = {};
  bool _followingOnly = false;
  final Set<String> _followedHexes = {};

  LoadState get state => _state;
  String get searchQuery => _searchQuery;
  bool get followingOnly => _followingOnly;

  /// Read-only views so screens can't modify the sets behind our back
  /// (which would skip notifyListeners).
  Set<AircraftCategory> get selectedCategories =>
      Set.unmodifiable(_selectedCategories);

  bool isFollowed(String hex) => _followedHexes.contains(hex);

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategories.isNotEmpty ||
      _followingOnly;

  /// All loaded aircraft (empty while loading or after an error).
  List<Aircraft> get allAircraft => switch (_state) {
    Loaded(:final aircraft) => aircraft,
    Loading() || LoadFailed() => const [],
  };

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

  Future<void> load() async {
    _state = const Loading();
    notifyListeners();
    try {
      final aircraft = await _repository.fetchMilitaryAircraft();
      _state = Loaded(aircraft);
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

  void toggleFollow(String hex) {
    if (!_followedHexes.remove(hex)) {
      _followedHexes.add(hex);
    }
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategories.clear();
    _followingOnly = false;
    notifyListeners();
  }
}
