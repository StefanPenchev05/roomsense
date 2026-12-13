import 'package:flutter/foundation.dart';

import '../domain/preferences.dart';

enum SaveState { saved, saving, recovered, unavailable, failed }

class SettingsController extends ChangeNotifier {
  SettingsController([this._store]);
  final PreferencesStore? _store;
  Preferences _value = const Preferences();
  Preferences get value => _value;
  SaveState state = SaveState.saved;
  Future<void> _writes = Future.value();
  Future<void> get saved => _writes;
  bool _disposed = false;

  static Future<SettingsController> restore(PreferencesStore store) async {
    final controller = SettingsController(store);
    try {
      final json = await store.read();
      if (json != null) {
        final loaded = Preferences.decode(json);
        controller._value = loaded.value;
        if (loaded.repaired) controller.state = SaveState.recovered;
      }
    } on FormatException {
      controller.state = SaveState.recovered;
    } catch (_) {
      controller.state = SaveState.unavailable;
    }
    return controller;
  }

  void set<T extends Object>(Setting<T> key, T value) {
    if (_value.get(key) != value) _apply(_value.withValue(key, value));
  }

  void reset([SettingsGroup? category]) => _apply(_value.reset(category));
  void retry() => _apply(_value);

  void _apply(Preferences next) {
    _value = next;
    final store = _store;
    state = store == null ? SaveState.saved : SaveState.saving;
    if (store != null) {
      // Serialize disk replacements so an older write cannot win a race.
      _writes = _writes.then((_) async {
        if (next != _value) return;
        try {
          await store.write(next.toJson());
          if (next == _value) state = SaveState.saved;
        } catch (_) {
          if (next == _value) state = SaveState.failed;
        }
        if (!_disposed && next == _value) notifyListeners();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
