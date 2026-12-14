import 'account.dart';
import 'access.dart';
import 'session_repository.dart';
import 'user_profile.dart';

enum AuthFailure implements Exception {
  deactivated('This account is deactivated. Contact an administrator.'),
  credentials('Incorrect email or password.'),
  duplicate('This email address is already in use.'),
  email('Enter a valid email address.'),
  password('Use at least 8 characters, including a letter and a number.'),
  samePassword('Choose a different password.'),
  currentPassword('Your current password is incorrect.'),
  unavailable('Authentication is unavailable. Try again.'),
  expired('Your session expired. Sign in again.'),
  invalidSession('This session is no longer valid. Sign in again.'),
  invalidLink('This recovery link is invalid. Request a new link.'),
  expiredLink('This recovery link expired. Request a new link.'),
  usedLink('This recovery link has already been used. Request a new link.'),
  cooldown('Please wait 30 seconds between requests.');

  const AuthFailure(this.message);
  final String message;
}

abstract final class PasswordPolicy {
  static bool accepts(String value) =>
      value.runes.length >= 8 &&
      RegExp(r'\p{L}', unicode: true).hasMatch(value) &&
      RegExp(r'[0-9]').hasMatch(value);

  static int strength(String value) {
    if (value.isEmpty) return 0;
    if (!accepts(value)) return 1;
    return value.runes.length >= 12 ? 3 : 2;
  }
}

/// One desktop session. No bearer credentials are exposed to widgets.
class AuthSession implements SessionRepository {
  const AuthSession(
    this.account,
    this.expires,
    this.passwordChanged, {
    this.access,
    this.started,
  });
  final SessionAccess? access;
  final DateTime? started;
  bool allows(Permission p) =>
      account.active &&
      (access?.allows(p) ??
          AppRole.fromLabel(account.owner.role).defaults.contains(p));
  final Account account;
  final DateTime expires;
  final DateTime? passwordChanged;

  @override
  Future<UserProfile> loadCurrentUser() async => account.owner;
}

typedef RecoveryRequest = ({DateTime resendAt, String? demoLink});

abstract interface class AuthenticationRepository {
  Future<AuthSession?> restore();
  Future<AuthSession> signIn(
    String email,
    String password, {
    required bool remember,
  });
  Future<void> signOut();
  Future<void> register({
    required String first,
    required String last,
    required String email,
    required String password,
  });
  Future<void> checkEmail(String email, {required String accountId});
  Future<RecoveryRequest> requestRecovery(String email);
  Future<void> validateLink(String link);
  Future<void> resetPassword(String link, String password);
  Future<void> changePassword(String current, String password);
}
