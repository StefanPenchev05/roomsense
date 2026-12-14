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
  bool get initialLoading => busy && data == null && !unavailable;
  bool _disposed = false;

  Future<void> load() async {
    if (_disposed || busy) return;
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

  Future<bool> change(
    ProfileEvent event, {
    PersonalInfo? info,
    String? current,
    String? password,
  }) async {
    if (_disposed || busy) return false;
    if (event != ProfileEvent.logout && (data == null || account == null)) {
      return false;
    }
    busy = true;
    failure = null;
    notifyListeners();
    try {
      final auth = _service.authentication;
      if (event == ProfileEvent.logout) {
        await (_service.grant?.access?.signOut(activityStore: _service.store) ??
            auth?.signOut());
      } else if (event == ProfileEvent.password) {
        if (auth == null || current == null || password == null) return false;
        await (_service.grant?.access?.changePassword(current, password) ??
            auth.changePassword(current, password));
      }
      if (account != null && data != null) {
        data = await _service.change(account!, data!, event, info: info);
      }
      recovered = false;
      if (!_disposed && event == ProfileEvent.logout) onSignedOut?.call();
      return true;
    } on AuthFailure catch (error) {
      failure =
          error == AuthFailure.unavailable && event == ProfileEvent.updated
          ? null
          : error;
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
