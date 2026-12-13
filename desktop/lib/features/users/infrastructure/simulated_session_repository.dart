import '../domain/session_repository.dart';
import '../domain/user_profile.dart';

class SimulatedSessionRepository implements SessionRepository {
  const SimulatedSessionRepository({
    this.profile = const (name: 'Alex Morgan', role: 'Administrator'),
  });

  final UserProfile profile;

  @override
  Future<UserProfile> loadCurrentUser() async => profile;
}
