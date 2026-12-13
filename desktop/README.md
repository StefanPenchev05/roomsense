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

## Feature-first architecture

Each section owns its page in [lib/features](lib/features). The [app](lib/app) wires dependencies, applies the theme and hosts the desktop shell. The [section registry](lib/app/navigation/section.dart) connects each page to the sidebar, search, breadcrumbs and macOS menu. [Shared presentation](lib/shared/presentation) contains reusable widgets with no knowledge of the app shell or feature modules.

| Feature | Planned responsibility |
| --- | --- |
| [overview](lib/features/overview) | Summaries across rooms, devices and alerts |
| [monitoring](lib/features/monitoring) | Current environmental readings |
| [analytics](lib/features/analytics) | Historical measurements and comparisons |
| [rooms](lib/features/rooms) | Room identity, details and assignments |
| [devices](lib/features/devices) | Sensor inventory and connectivity |
| [alerts](lib/features/alerts) | Alert conditions and notifications |
| [system_health](lib/features/system_health) | Raspberry Pi and service health |
| [users](lib/features/users) | Current session, authentication and user access |
| [settings](lib/features/settings) | Application preferences |

### Inside a feature

Create a layer when it has a responsibility. The placeholder pages only need presentation. The [users feature](lib/features/users) also supplies the existing simulated profile and illustrates the four layers.

| Layer | Owns | Dependencies within the feature |
| --- | --- | --- |
| Domain | Entities, rules and repository contracts | Plain Dart |
| Application | Use cases and coordination of reads and writes | Domain, plain Dart |
| Infrastructure | Simulated sources, future API adapters and data conversion | Domain contracts |
| Presentation | Flutter widgets, view state and formatting | Application and domain |

[RoomSenseApp.simulated](lib/app/roomsense_app.dart) passes a [simulated repository](lib/features/users/infrastructure/simulated_session_repository.dart) into [UserSession](lib/features/users/application/user_session.dart). The session shares one profile read, including while it is pending. A failed read can be retried. A new session starts with its own profile. [SessionScope](lib/features/users/presentation/session_scope.dart) makes the same session available above the navigator, including in dialogs.

To connect a backend later, implement [SessionRepository](lib/features/users/domain/session_repository.dart) in the users infrastructure layer and inject it when constructing the app. Keep transport details and [API payloads](../docs/contracts.md) in infrastructure.

### Extend a section

1. Replace the shared placeholder inside the existing feature page. Its registration stays in place. Keep feature-specific widgets and view state in its presentation folder.
2. Give each data set one owner. For example, Rooms and Overview should read the same room catalog. Wire a single implementation in the app and pass its public contract to both consumers. Avoid importing another feature's widgets or repository implementation.
3. Keep tests alongside the matching paths under `test/features/<feature>/`. Update the [shell tests](test/app/navigation/desktop_shell_test.dart) when a destination graduates from its placeholder. The [session tests](test/features/users/application/user_session_test.dart) show how to substitute a repository without building a widget tree.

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
