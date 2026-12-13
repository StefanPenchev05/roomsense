import 'package:flutter/widgets.dart';

import '../application/profile_service.dart';
import '../domain/account.dart';

export '../domain/account.dart';

class ProfileController extends ChangeNotifier {
  ProfileController(this._service);
  final ProfileService _service;
  Account? account;
  ProfileRecord? data;
  bool signedOut = false;
  bool recovered = false;
  bool unavailable = false;
  bool busy = false;
  bool _disposed = false;

  Future<void> load() async {
    if (busy) return;
    busy = true;
    unavailable = false;
    notifyListeners();
    try {
      final result = await _service.open();
      account = result.account;
      data = result.data;
      recovered = result.recovered;
    } catch (_) {
      unavailable = true;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> change(ProfileEvent event, {PersonalInfo? info}) async {
    if (busy || data == null || account == null) return false;
    busy = true;
    notifyListeners();
    try {
      data = await _service.change(account!, data!, event, info: info);
      recovered = false;
      if (event == ProfileEvent.logout) signedOut = true;
      if (event == ProfileEvent.login) signedOut = false;
      return true;
    } catch (_) {
      return false;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class ProfileScope extends InheritedNotifier<ProfileController> {
  const ProfileScope({
    super.key,
    required super.notifier,
    required super.child,
  });
  static ProfileController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProfileScope>()!.notifier!;
}
