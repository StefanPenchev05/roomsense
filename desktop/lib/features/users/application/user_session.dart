import '../domain/session_repository.dart';
import '../domain/user_profile.dart';

/// Share an in-flight read and its result for the lifetime of this session.
/// A failed read can be retried by the next caller.
final class UserSession {
  UserSession(this._repository);

  final SessionRepository _repository;
  Future<UserProfile>? _profile;

  Future<UserProfile> get currentUser => _profile ??= _load();

  Future<UserProfile> _load() async {
    try {
      return await Future.sync(_repository.loadCurrentUser);
    } catch (_) {
      _profile = null;
      rethrow;
    }
  }
}
