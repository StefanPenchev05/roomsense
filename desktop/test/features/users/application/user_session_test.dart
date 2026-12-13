import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/users/application/user_session.dart';
import 'package:roomsense/features/users/domain/session_repository.dart';
import 'package:roomsense/features/users/domain/user_profile.dart';

class _Repository implements SessionRepository {
  _Repository(this.load);
  final Future<UserProfile> Function() load;
  int reads = 0;

  @override
  Future<UserProfile> loadCurrentUser() {
    reads++;
    return load();
  }
}

void main() {
  const profile = (name: 'Sam Lee', role: 'Viewer');

  test('concurrent and subsequent readers share a single load', () async {
    final pending = Completer<UserProfile>();
    final repository = _Repository(() => pending.future);
    final session = UserSession(repository);

    final first = session.currentUser;
    final second = session.currentUser;
    expect(repository.reads, 1);
    pending.complete(profile);
    expect(await first, profile);
    expect(await second, profile);
    expect(await session.currentUser, profile);
    expect(repository.reads, 1);
  });

  test('failed reads can be retried without creating a new session', () async {
    var unavailable = true;
    final repository = _Repository(() async {
      if (unavailable) throw StateError('Unavailable');
      return profile;
    });
    final session = UserSession(repository);

    await expectLater(session.currentUser, throwsStateError);
    unavailable = false;
    expect(await session.currentUser, profile);
    expect(repository.reads, 2);
  });

  test('a new session never inherits a previous profile', () async {
    UserProfile account = profile;
    final repository = _Repository(() async => account);
    final first = UserSession(repository);
    expect(await first.currentUser, profile);

    account = (name: 'Avery Jones', role: 'Administrator');
    expect(await UserSession(repository).currentUser, account);
    expect(await first.currentUser, profile);
    expect(repository.reads, 2);
  });
}
