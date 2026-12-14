import 'package:shared_preferences/shared_preferences.dart';

/// Saves the hex codes of followed aircraft between app launches.
///
/// An interface so the controller can be tested without real storage, and
/// so the storage technology could change without touching the controller.
abstract interface class FollowedStorage {
  Future<Set<String>> load();
  Future<void> save(Set<String> hexes);
}

/// Stores the set as a string list in SharedPreferences (a small key-value
/// file on the device; like Android's SharedPreferences, which it uses).
class SharedPrefsFollowedStorage implements FollowedStorage {
  const SharedPrefsFollowedStorage();

  static const _key = 'followed_hexes';

  @override
  Future<Set<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const []).toSet();
  }

  @override
  Future<void> save(Set<String> hexes) async {
    final prefs = await SharedPreferences.getInstance();
    // Sorted only so the stored value is stable and easy to read.
    await prefs.setStringList(_key, hexes.toList()..sort());
  }
}
