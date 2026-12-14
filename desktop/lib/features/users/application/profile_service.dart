import '../domain/account.dart';
import '../domain/access.dart';
import '../domain/authentication.dart';
import '../domain/user_profile.dart';
import 'user_session.dart';

/// Session metadata and the local, editable portion have separate trust boundaries.
abstract interface class AccountSource {
  Account accountFor(UserProfile owner);
  ProfileRecord initialProfile(Account account, DateTime now);
}

class ProfileService {
  ProfileService(
    this.session,
    this.source,
    this.store, {
    this.grant,
    this.authentication,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;
  final AuthSession? grant;
  final AuthenticationRepository? authentication;
  final UserSession session;
  final AccountSource source;
  final ProfileStore? store;
  final DateTime Function() _clock;

  Future<({Account account, ProfileRecord data, bool recovered})> open() async {
    final account =
        grant?.account ?? source.accountFor(await session.currentUser);
    ProfileRecord? saved;
    var recovered = false;
    try {
      saved = await store?.read(account.id);
    } on FormatException {
      recovered = true;
    }
    final now = _clock();
    var profile = saved ?? source.initialProfile(account, now);
    final changed = grant?.passwordChanged;
    final previous = profile.latest(ProfileEvent.password);
    if (changed != null && (previous == null || changed.isAfter(previous))) {
      profile = profile.record(ProfileEvent.password, changed);
    }
    final started = grant?.started ?? now;
    final data =
        grant?.started != null && profile.latest(ProfileEvent.login) == started
        ? profile
        : profile.record(ProfileEvent.login, started);
    return (account: account, data: data, recovered: recovered);
  }

  Future<ProfileRecord> change(
    Account account,
    ProfileRecord data,
    ProfileEvent event, {
    PersonalInfo? info,
  }) async {
    // Session-bound logout records activity against the current profile
    // in the authentication queue, never against this cached copy.
    if (event == ProfileEvent.logout && grant?.access != null) return data;
    if (event != ProfileEvent.logout &&
        grant?.allows(Permission.profile) == false) {
      throw AuthFailure.invalidSession;
    }
    if (info != null && info.errors.isNotEmpty) {
      throw ArgumentError('Invalid personal details');
    }
    if (grant?.access == null &&
        info != null &&
        info.email != data.info.email) {
      await authentication?.checkEmail(info.email, accountId: account.id);
    }

    final next = data.record(event, _clock(), changes: info);
    try {
      final access = grant?.access;
      if (access != null && store != null) {
        await access.saveProfile(store!, next);
      } else {
        await store?.write(account.id, next);
      }
    } catch (_) {
      // A failure to log activity must not lock users out of the simulation.
      if (event != ProfileEvent.login &&
          event != ProfileEvent.logout &&
          event != ProfileEvent.password) {
        rethrow;
      }
    }
    return next;
  }
}
