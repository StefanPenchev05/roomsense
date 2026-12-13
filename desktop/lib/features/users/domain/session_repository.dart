import 'user_profile.dart';

abstract interface class SessionRepository {
  Future<UserProfile> loadCurrentUser();
}
