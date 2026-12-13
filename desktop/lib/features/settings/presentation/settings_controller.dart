import 'package:flutter/foundation.dart';

import '../domain/preferences.dart';

enum SaveState { saved, saving, recovered, unavailable, failed }

class SettingsController extends ChangeNotifier {
  SettingsController([this._store]) : ready = Future.value();
  final PreferencesStore? _store;
  Preferences _value = const Preferences();
  Preferences get value => _value;
  final _names = <String, String>{};
  String? _accountId;

  // Older releases only had Alex's profile. Preserve its existing alias.
  void selectAccount(String? id) {
    if (_accountId == id) return;
    if (_accountId == null && _value.get(Pref.name).isNotEmpty) {
      _names['RS-1042'] = _value.get(Pref.name);
    }
    _accountId = id;
    _value = _value.withValue(Pref.name, _names[id] ?? '');
  }

  SaveState state = SaveState.saved;
  Preferences? _pending;
  Future<void> _writes = Future.value();
  Future<void> get saved => _writes;
  bool _disposed = false;

  /// Start the disk read without blocking the application's first frame.
  SettingsController.restoring(PreferencesStore store) : _store = store {
    ready = _read(store);
  }

  late final Future<void> ready;
  bool _initializing = false;
  bool get initializing => _initializing;

  static Future<SettingsController> restore(PreferencesStore store) async {
    final controller = SettingsController.restoring(store);
    await controller.ready;
    return controller;
  }

  Future<void> _read(PreferencesStore store) async {
    _initializing = true;
    try {
      final json = await store.read();
      if (json != null) {
        final loaded = Preferences.decode(json);
        _value = loaded.value;
        final names = json['displayNames'];
        if (names is Map) {
          for (final entry in names.entries) {
            if (entry.key is String && Pref.name.accepts(entry.value)) {
              _names[entry.key] = entry.value;
            }
          }
        }
        if (loaded.repaired) state = SaveState.recovered;
      }
    } on FormatException {
      state = SaveState.recovered;
    } catch (_) {
      state = SaveState.unavailable;
    }
    _initializing = false;
    if (!_disposed) notifyListeners();
  }

  void set<T extends Object>(Setting<T> key, T value) {
    if (_value.get(key) != value) _apply(_value.withValue(key, value));
  }

  void reset([SettingsGroup? category]) => _apply(_value.reset(category));
  void retry() => _apply(_value);

  void _apply(Preferences next) {
    _value = next;
    final json = next.toJson();
    if (_accountId != null) {
      final name = next.get(Pref.name);
      if (name.isEmpty) {
        _names.remove(_accountId);
      } else {
        _names[_accountId!] = name;
      }
      json.remove(Pref.name.id);
    }
    if (_names.isNotEmpty) json['displayNames'] = Map.of(_names);
    final store = _store;
    state = store == null ? SaveState.saved : SaveState.saving;
    if (store != null) {
      _pending = next;
      // Serialize disk replacements so an older write cannot win a race.
      _writes = _writes.then((_) async {
        if (next != _pending) return;
        try {
          await store.write(json);
          if (next == _pending) state = SaveState.saved;
        } catch (_) {
          if (next == _pending) state = SaveState.failed;
        }
        if (!_disposed && next == _pending) notifyListeners();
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
