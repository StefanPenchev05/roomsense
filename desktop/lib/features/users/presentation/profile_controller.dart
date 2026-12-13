import 'package:flutter/widgets.dart';

import '../application/profile_service.dart';
import '../domain/account.dart';
import '../domain/authentication.dart';

export '../domain/account.dart';

class ProfileController extends ChangeNotifier {
  ProfileController(this._service);
  final ProfileService _service;
  Account? account;
  ProfileRecord? data;
  AuthFailure? failure;
  VoidCallback? onSignedOut;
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

  Future<bool> change(ProfileEvent event, {PersonalInfo? info, String? current, String? password}) async {
    if (busy) return false;
    if (data == null || account == null) {
      if (event != ProfileEvent.logout) return false;
      try {
        await _service.authentication!.signOut();
        if (!_disposed) onSignedOut?.call();
        return true;
      } catch (_) {
        return false;
      }
    }
    busy = true;
    failure = null;
    notifyListeners();
    try {
      if (event == ProfileEvent.password) {
        await _service.authentication!.changePassword(current!, password!);
      }
      data = await _service.change(account!, data!, event, info: info);
      recovered = false;
      if (!_disposed && event == ProfileEvent.logout) onSignedOut?.call();
      return true;
    } on AuthFailure catch (error) {
      failure = error;
      return false;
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
