# RoomSense desktop

RoomSense is a Flutter desktop prototype for indoor environmental monitoring. The shell opens on Overview. All nine sections have navigable placeholders. A simulated user is available throughout the app. No sensor, server, database or credentials are required.

## Run locally

Use Flutter 3.50 or later with Dart 3.14 and the native toolchain for your desktop. This project was created with Flutter 3.50.3. From the repository root, run these commands.

```sh
cd desktop
flutter doctor
flutter pub get
```

Choose the command for your host operating system.

| Host | Run | Build a release |
| --- | --- | --- |
| macOS | `flutter run -d macos` | `flutter build macos` |
| Windows | `flutter run -d windows` | `flutter build windows` |
| Linux | `flutter run -d linux` | `flutter build linux` |

Open section search with **⌘ K** on macOS or **Ctrl K** on Windows and Linux. Use the arrow keys to highlight a result, Enter to open it and Escape to dismiss search. The sidebar can collapse to icons and opens as a drawer on smaller windows. The moon or sun switches theme. Navigation and theme choices last for the current session.

On macOS, the **View** menu also lists all nine sections. **⌘ ,** opens the Settings placeholder.

## Extend a section

1. Add the page and its local widgets under `lib/features/<section>/` when the feature is ready.
2. Update `_pageFor` in [DesktopShell](lib/navigation/desktop_shell.dart) to return that widget for its [Section](lib/navigation/section.dart). Keep the shared placeholder for the remaining destinations. The sidebar, search and breadcrumb already use this registry.
3. Reuse [the theme](lib/app/theme.dart) and read the active profile with `Session.of(context).user`. [RoomSenseApp](lib/app/roomsense_app.dart) supplies the [demo user](lib/app/session.dart) above the navigator, so dialogs see the same profile.
4. As rooms, devices and readings are added, provide shared in-memory data above the pages that use it. Keep [server contracts](../docs/contracts.md) and future network calls separate from widget code.
5. Update [the shell tests](test/desktop_shell_test.dart) to expect the new page for that destination and add feature tests.

## Check changes

Run these commands from `desktop/`.

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

The navigation tests exercise Flutter's desktop platform variants. Native release builds still require the matching operating system.

## Visual assets

The [RoomSense mark](branding/mark.svg) is the source for the sidebar and desktop icons. The [study illustration](assets/images/study.png) was made with the built-in image generator using this [prompt](branding/study-prompt.txt). Flutter draws the surrounding sensor symbols. The app bundles [Inter](assets/fonts/OFL.txt) and uses [Lucide icons](https://pub.dev/packages/lucide_icons_flutter) locally.
