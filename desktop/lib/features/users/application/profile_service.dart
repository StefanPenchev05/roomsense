import '../domain/account.dart';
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
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;
  final UserSession session;
  final AccountSource source;
  final ProfileStore? store;
  final DateTime Function() _clock;

  Future<({Account account, ProfileRecord data, bool recovered})> open() async {
    final account = source.accountFor(await session.currentUser);
    ProfileRecord? saved;
    var recovered = false;
    try {
      saved = await store?.read(account.id);
    } on FormatException {
      recovered = true;
    }
    final now = _clock();
    final data = (saved ?? source.initialProfile(account, now)).record(
      ProfileEvent.login,
      now,
    );
    return (account: account, data: data, recovered: recovered);
  }

  Future<ProfileRecord> change(
    Account account,
    ProfileRecord data,
    ProfileEvent event, {
    PersonalInfo? info,
  }) async {
    if (info != null && info.errors.isNotEmpty) {
      throw ArgumentError('Invalid personal details');
    }
    final next = data.record(event, _clock(), changes: info);
    try {
      await store?.write(account.id, next);
    } catch (_) {
      // A failure to log activity must not lock users out of the simulation.
      if (event != ProfileEvent.login && event != ProfileEvent.logout) rethrow;
    }
    return next;
  }
}
