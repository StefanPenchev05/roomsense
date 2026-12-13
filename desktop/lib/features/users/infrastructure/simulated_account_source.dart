import '../application/profile_service.dart';
import '../domain/account.dart';
import '../domain/user_profile.dart';

class SimulatedAccountSource implements AccountSource {
  const SimulatedAccountSource();
  @override
  Account accountFor(UserProfile owner) {
    final admin = owner.role == 'Administrator';
    final id = owner.name == 'Alex Morgan'
        ? 'RS-1042'
        : 'RS-${owner.name.codeUnits.fold<int>(17, (hash, unit) => (hash * 31 + unit) & 0x7fffffff)}';
    return Account(
      id: id,
      owner: owner,
      workspace: 'RoomSense Lab',
      created: DateTime.utc(2025, 9, 15),
      active: true,
      permissions: [
        'View measurements and history',
        if (admin) ...['Manage rooms and devices', 'Manage workspace access'],
      ],
    );
  }

  @override
  ProfileRecord initialProfile(Account account, DateTime now) {
    final words = account.owner.name.trim().split(RegExp(r'\s+'));
    final username = words
        .join('.')
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9.]'), '');
    return ProfileRecord(
      (
        first: words.first,
        last: words.skip(1).join(' '),
        username: username,
        email: '$username@roomsense.example',
        bio: '',
        photo: null,
      ),
      [
        (
          event: ProfileEvent.logout,
          at: now.subtract(const Duration(hours: 15)).toUtc(),
        ),
        (
          event: ProfileEvent.login,
          at: now.subtract(const Duration(hours: 23)).toUtc(),
        ),
        (
          event: ProfileEvent.password,
          at: now.subtract(const Duration(days: 18)).toUtc(),
        ),
      ],
    );
  }
}
