import 'package:material_ui/material_ui.dart';

/// Small texts kept between app launches: the language, the game in
/// progress. `main.dart` backs it with the phone's preferences; tests use
/// [MemoryStore].
abstract class Store {
  String? read(String key);

  Future<void> write(String key, String value);

  Future<void> remove(String key);

  /// Opens a store with [open]. If that fails, the app still starts, with a
  /// store that forgets everything when the app closes.
  static Future<Store> open(Future<Store> Function() open) async {
    try {
      return await open();
    } catch (error) {
      debugPrint('Storage unavailable, nothing will be kept: $error');
      return MemoryStore();
    }
  }

  /// Writes and logs a failure instead of throwing: a full or broken
  /// storage must not stop the game. Returns whether it is saved.
  Future<bool> tryWrite(String key, String value) async {
    try {
      await write(key, value);
      return true;
    } catch (error) {
      debugPrint('Not saved ($key): $error');
      return false;
    }
  }

  /// Removes and logs a failure instead of throwing.
  Future<void> tryRemove(String key) async {
    try {
      await remove(key);
    } catch (error) {
      debugPrint('Not removed ($key): $error');
    }
  }
}

class MemoryStore extends Store {
  MemoryStore([Map<String, String>? values]) : _values = {...?values};

  final Map<String, String> _values;

  @override
  String? read(String key) => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}

/// Gives the app's [Store] to the screens below it.
class StoreScope extends InheritedWidget {
  const StoreScope({super.key, required this.store, required super.child});

  final Store store;

  static Store of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.store;

  @override
  bool updateShouldNotify(StoreScope oldWidget) => store != oldWidget.store;
}
