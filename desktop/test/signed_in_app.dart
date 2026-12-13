import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/domain/account.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

/// Start workspace tests at the same restored-session boundary as a relaunch.
/// Profile tests can independently inject a failing editable profile store.
Future<RoomSenseApp> signedInApp({
  SettingsController? settings,
  ProfileStore? profileStore,
  bool viewer = false,
}) async {
  final auth = SimulatedAuthentication(iterations: 2);
  await auth.signIn(demoEmails[viewer ? 1 : 0], demoPassword, remember: true);
  return RoomSenseApp(
    authentication: auth,
    settings: settings,
    profileStore: profileStore ?? auth.profiles,
    overviewRepository: SimulatedTelemetryRepository(),
  );
}
