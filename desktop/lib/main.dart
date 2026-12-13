import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app/roomsense_app.dart';
import 'features/rooms/infrastructure/local_room_store.dart';
import 'features/settings/infrastructure/local_preferences.dart';
import 'features/settings/presentation/settings_controller.dart';
import 'features/users/infrastructure/local_profile_store.dart';
import 'features/users/infrastructure/local_auth_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Inter'], license);
  });
  final settings = await SettingsController.restore(LocalPreferences());
  runApp(
    RoomSenseApp.simulated(
      settings: settings,
      profileStore: LocalProfileStore(),
      authStore: LocalAuthStore(),
      roomStore: LocalRoomStore(),
    ),
  );
}
