# RoomSense desktop

RoomSense is a Flutter desktop prototype for indoor environmental monitoring. The shell opens on Overview. Live monitoring, Analytics and Rooms share its simulated data. Settings configures these views and the shared simulation. The other four sidebar sections have navigable placeholders. The account menu opens a dedicated personal profile. No sensor, server, database or credentials are required.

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

Open section search with **⌘ K** on macOS or **Ctrl K** on Windows and Linux. Use the arrow keys to highlight a result, Enter to open it and Escape to dismiss search. The sidebar can collapse to icons and opens as a drawer on smaller windows. The moon or sun switches theme. Your theme persists across launches.

On macOS, the **View** menu also lists all nine sections. **⌘ ,** opens Settings.

## Manage rooms

Open **Rooms** from the sidebar. The summary filters by health. Search by name, code, location or device ID, filter for reading issues or disconnected devices, or sort by name, device count or latest reading. Select a room for its hour-long trends, assignments, threshold ranges and recent alerts.

- **Add room** accepts a unique name, an optional room code, type, location and description. A room can start without devices. Cancel or press Escape to discard a draft after confirmation.
- **Manage assignments** lists the simulated inventory. Select devices to assign them, or clear their checkboxes to release them. Moving a device from another room requires confirmation. When several sensors report the same metric, the room displays their mean and lists individual readings. Health checks evaluate each channel separately.
- **Edit thresholds** enables per-room warning and critical bands. Temperature and humidity have both lower and upper limits. CO₂ and noise have upper limits. RoomSense converts temperature entries back to Celsius before evaluation. Restoring defaults affects subsequent observations.
- **Compare rooms** shows current values, health, device availability and active alert counts. Select rooms and choose **Compare history** to carry the selection into Analytics. The room detail view also links to filtered Live monitoring and Analytics.
- **Remove room** asks for confirmation, unassigns its devices and retires its unique ID. Analytics still offers removed rooms. A new room with the same name receives a different ID.

The app saves room edits, changes of assignment, limit revisions and the simulation start time in `roomsense-rooms.json` in the application support directory. The simulator regenerates its rolling seven-day history using the room and limits in effect at each timestamp. Room configuration is separate from application preferences and the personal profile. **No rooms** and **No devices** temporarily hide data. Editing from either preview resumes live simulation. A failed write leaves the previous configuration in place.

## My profile

Open the account menu at the bottom of the sidebar and choose **My profile**. You can also use **Settings → Account → My profile** or the **RoomSense** menu on macOS. **Users & access** remains reserved for future administration.

- **Edit profile** changes your name, username, email address, optional description and picture. Choose a PNG or JPEG up to 8 MB and 40 megapixels. **Save changes** updates the sidebar and account details. Cancel or press Escape to review unsaved changes before discarding them.
- **Preferences** opens the corresponding Settings tab. The display name is the same preference in both places. Clearing it or resetting Account settings restores the full name and preserves the rest of the profile.
- **Account security** simulates password changes, two-factor status and a single desktop session. **Sign out** ends the current simulation. Select **Continue as …** to return. A new launch starts a simulated session. RoomSense never asks for credentials or contacts an authentication service.
- **Recent activity** shows timestamped changes and session events. Choose **View all** for up to 30 entries. The role and permissions come from the simulated workspace and are read-only.

RoomSense stores the editable profile, a resized PNG copy of the picture and simulated activity in `roomsense-profile-<account ID>.json` in the local application support directory. The file is unencrypted. Use sample information. The original picture can be moved or deleted after saving. If the file is malformed, the profile shows a warning and simulated defaults. If storage is unavailable, you can retry.

## Application settings

Select a tab below the Settings heading to open a category. The tabs stay visible while you scroll through its controls. In smaller windows, scroll horizontally or use the arrows at either end of the bar to reach more tabs.

RoomSense restores preferences from `roomsense-preferences.json` in the operating system’s application support directory before displaying the workspace. Changes save locally, even during simulated outages. Invalid fields fall back to their defaults. If a save fails, changes remain active in memory and **Retry** writes the latest preferences.

- **Appearance** controls light, dark or automatic mode, text size and reduced motion. **Language & region** offers English, French and automatic language selection with an English fallback. Date and time use system locale defaults unless overridden. Calendar ranges follow the selected time zone, including daylight-saving changes.
- **Measurements** controls precision and Celsius or Fahrenheit across all three views. Threshold checks and statistics use the original sensor values. Pressure units are saved for future hardware. The current devices report temperature, humidity, CO₂ and noise.
- **Monitoring** sets initial rooms, measurements, periods and refresh intervals. Temporary filters stay in their views. With automatic refresh off, the app requests one initial snapshot and provides manual refresh controls. Hiding outdated readings leaves alerts and historical data available.
- **Notifications** previews event, severity, delivery and Do Not Disturb rules locally. No operating system alerts or sounds are emitted. **Connection** simulates API access without network requests. Try `https://room.invalid/api` to simulate an unreachable endpoint or **Slow connection** with a one-second timeout. **Reset category** restores connection defaults.
- **Data & storage** controls the filename, separator, headings, gaps, display units and regional timestamps for CSV files. Clearing cached chart series preserves measurements. Resetting the simulation replaces its in-memory samples. Neither action deletes existing exports or preferences.
- **Account** shows the signed-in user and role, edits the shared display name and links to **My profile**. **About** includes build, platform, project and licence information.

**Reset category** and **Reset all settings** ask for confirmation. They preserve measurements and exported files.

## Explore the dashboard

- Select a measurement or use the trend menu. Choose **1h**, **6h**, **24h** or **7d**. Hover or drag across the plot, or focus it and use the arrow keys to inspect readings. Escape hides the cursor. The hollow marker identifies the largest significant 30-minute change in a continuous series.
- **All rooms** averages only reporting rooms at each timestamp. The four cards always compare current readings with six hours ago. The room filter applies to the cards, chart, health summary and alerts. The room table stays visible for comparison.
- Select a room or alert to inspect the room’s sensors, assigned devices, timestamps and acknowledgement status. Select **Devices online** for the device list or **Last sync** for system connectivity.
- Use **Simulation mode** in the toolbar to try healthy conditions, sensor issues, infrastructure outages, empty registries, slow loading and request errors. An outage retains the last snapshot. Retry or manual refresh restores the simulated link. A request error affects one fetch.

The live simulation starts with six rooms and twelve devices. Overview refreshes every 30 seconds by default. Dashboard history spans seven days with two-minute samples. A reading becomes outdated after five minutes. Missing values remain gaps. The [metric thresholds](lib/features/telemetry/domain/environment.dart) are illustrative prototype settings.

## Explore live monitoring

- Open **Live monitoring** from the sidebar, search, or the Overview shortcut. Start with all rooms or select several rooms and measurements, then choose **Done**. Device and sensor menus narrow the comparison to compatible channels. **Reset filters** restores the whole building.
- Switch between **5m**, **15m**, **30m** and **1h**. Each line represents one room. Hover a row to isolate its line. Hover or drag over a plot to inspect samples. Click a point or row to open its details. With the plot focused, use Left and Right for time, Up and Down for rooms, Enter for details and Escape to clear the cursor.
- Select the status next to the gauge to inspect the configured thresholds. Amber and red shading highlight warning and critical ranges. Statistics use only received samples. The recent readings list uses the same filters and has its own condition selector.
- The simulator supplies a rolling hour of five-second samples for temperature, humidity, CO₂ and noise. The refresh selector controls how often the screen receives the latest snapshot. **Pause** holds the visible frame while collection continues. **Refresh readings** steps forward once while paused. **Resume** catches up. Changing simulation scenarios starts a new view.
- Try **Sensor issues** for a missing CO₂ reading in Conference A, stale humidity in Lab 204, a disconnected device in Open Office and a failed temperature sensor in the Library. The Lounge has no noise sensor. **Server offline** and **Backend disconnected** retain the last successful sync. Retry or refresh to reconnect.

## Explore historical data

- Open **Analytics** and select a measurement. Choose one or more rooms and select **Done**. The date menu offers the last hour, six hours, 24 hours, seven days or custom calendar dates within the available history. Custom dates include both selected days in the chosen time zone. The chart header shows the actual time span covered by readings.
- Choose raw samples or interval averages on the chart. Hover over the legend to highlight a room. Use the same pointer and keyboard controls as Live monitoring. Select a mean to inspect the readings in that interval, or select a raw point to locate it in the room’s history.
- **Room comparison** uses raw samples. **Change** shows how each room’s mean differs from the preceding period when that history is available. The summary gives each received reading equal weight and uses population standard deviation. **In range** is the percentage classified as healthy by the shared thresholds. Missing samples do not count toward statistics.
- Select a room row to inspect that room or **View readings** to browse the full selection. Filter by condition, including missing packets, and page through the results. The dialog keeps the snapshot you opened.
- **Export CSV** opens the native Save dialog. It exports the chosen measurement, rooms and date range at full resolution, independent of the chart interval. By default, UTF-8 rows include UTC time, room, device and sensor identifiers, value, unit, condition and quality. Gaps have an empty value and missing quality. Rooms without the selected sensor have no rows. Offline exports use the last successful snapshot.

## Feature-first architecture

Each section owns its page in [lib/features](lib/features). The [app](lib/app) wires dependencies, applies the theme and hosts the desktop shell. The [section registry](lib/app/navigation/section.dart) connects each page to the sidebar, search, breadcrumbs and macOS menu. [Shared presentation](lib/shared/presentation) contains reusable widgets with no knowledge of the app shell or feature modules.

| Feature | Planned responsibility |
| --- | --- |
| [overview](lib/features/overview) | Summaries across rooms, devices and alerts |
| [monitoring](lib/features/monitoring) | Live comparisons, inspection, filters and display controls |
| [telemetry](lib/features/telemetry) | Shared rooms, devices, channels, measurement rules, simulated source and polling |
| [analytics](lib/features/analytics) | Historical exploration, statistics, comparisons and CSV export |
| [rooms](lib/features/rooms) | Room information, timed device assignments, threshold revisions and room comparisons |
| [devices](lib/features/devices) | Sensor inventory and connectivity |
| [alerts](lib/features/alerts) | Alert conditions and notifications |
| [system_health](lib/features/system_health) | Raspberry Pi and service health |
| [users](lib/features/users) | Personal profile, session, simulated security and activity |
| [settings](lib/features/settings) | Application preferences |

### Inside a feature

Create a layer when it has a responsibility. The placeholder pages only need presentation. The [users feature](lib/features/users) also supplies the existing simulated profile and illustrates the four layers.

| Layer | Owns | Dependencies within the feature |
| --- | --- | --- |
| Domain | Entities, rules and repository contracts | Plain Dart |
| Application | Use cases and coordination of reads and writes | Domain, plain Dart |
| Infrastructure | Simulated sources, future API adapters and data conversion | Domain contracts |
| Presentation | Flutter widgets, view state and formatting | Application and domain |

[RoomSenseApp.simulated](lib/app/roomsense_app.dart) passes a [simulated repository](lib/features/users/infrastructure/simulated_session_repository.dart) into [UserSession](lib/features/users/application/user_session.dart). The session shares one identity read across callers. [ProfileService](lib/features/users/application/profile_service.dart) combines the assigned [account](lib/features/users/infrastructure/simulated_account_source.dart) with editable data from the injected [profile store](lib/features/users/infrastructure/local_profile_store.dart). [ProfileScope](lib/features/users/presentation/profile_controller.dart) shares the restored profile with the sidebar, Settings and dialogs above the navigator.

[SettingsController](lib/features/settings/presentation/settings_controller.dart) saves validated [preferences](lib/features/settings/domain/preferences.dart) through an injected [local store](lib/features/settings/infrastructure/local_preferences.dart). [SettingsScope](lib/features/settings/presentation/settings_scope.dart) shares one display formatter above the navigator. The shell applies monitoring defaults on launch and when the corresponding preference changes. [Notification policy](lib/features/settings/application/notification_policy.dart) is independent of the alert records.

The [room service](lib/features/rooms/application/room_service.dart) validates changes against the [directory](lib/features/rooms/domain/room_directory.dart) before it replaces the saved configuration. The [room projection](lib/features/rooms/application/room_projection.dart) assigns the simulator’s physical sensor channels to rooms for each interval. Reports, CSV exports and charts use this shared snapshot. Future permission checks can run at the room service boundary.

The [desktop shell](lib/app/navigation/desktop_shell.dart) connects all four screens to one [telemetry feed](lib/features/telemetry/presentation/telemetry_feed.dart). The [simulator](lib/features/telemetry/infrastructure/simulated_telemetry_repository.dart) produces both time resolutions from the same sensor model. The [history report](lib/features/analytics/application/history_report.dart), [overview report](lib/features/overview/application/overview_report.dart) and [monitoring report](lib/features/monitoring/application/monitoring_report.dart) derive their views in plain Dart. The [CSV writer](lib/features/analytics/infrastructure/save_history_csv.dart) uses the desktop file selector and writes the selected report off the UI thread. The monitoring controller owns filters and the paused frame. Navigation restores the dashboard polling interval when monitoring leaves the foreground.

Supply a [TelemetryRepository](lib/features/telemetry/domain/environment.dart) through the existing `RoomSenseApp.overviewRepository` parameter to replace the simulator for all three sections. Provide sensor IDs and align each time series with its snapshot timestamps. Gaps use null values. Sources without a fine-grained timeline fall back to the dashboard series. The toolbar exposes scenario controls only for the simulated source.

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
