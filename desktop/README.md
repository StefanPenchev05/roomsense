# RoomSense desktop

RoomSense is a Flutter desktop prototype for indoor environmental monitoring. Sign in to open Overview. Live monitoring, Analytics, Rooms, Devices, Alerts and System health share its simulated data. Settings configures these views and the shared simulation. Devices manages simulated sensor channels, assignments and device status. Teacher preferences stores personal classroom and comfort profiles. Recommendations uses these profiles to compare rooms. Administrators manage accounts in Users & access. The account menu opens a dedicated personal profile. No sensor, server, database or real account is required.

See the [integration review](INTEGRATION.md) for workflow coverage, release checks, limitations and backend integration priorities.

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

On macOS, the **View** menu lists the sections available to your role. **⌘ ,** opens Settings.

## Sign in and recover access

Use **sample information and a disposable password**. This local simulation does not verify ownership of an email address. Anyone who can access the app can open its demo recovery links. There is no backend, real email delivery, production token or two-factor challenge.

- **Demo account** fills the form. Select **Sign in** to continue. The flask menu offers role-labelled demo accounts and a simulated service outage. Choose **Restore authentication** in the same menu to resume.
- **Create account** registers a Viewer with a separate profile. Email addresses are case-insensitive. Use at least eight characters with a letter and a number.
- **Remember me** restores the session for up to 30 days from sign-in. Otherwise the session lasts up to eight hours and cannot be restored after exit. Select **Sign out** in the top-right toolbar or on **My profile** and confirm to clear the remembered session and close the workspace. In smaller windows, use the exit icon beside the bell. Room data, devices, measurements and app settings stay in place.
- **Forgot password? → Request reset link → Open demo link** opens a simulated email link. A link works once for 15 minutes within the current app run. Resending after 30 seconds replaces the previous link. The flask menu lets you reopen the last link or try an invalid link. Unknown addresses see the same flow and no account is created.
- Use the language and appearance menus before signing in or change the same preferences in Settings. Text size and reduced motion also apply before sign-in.

| Sample account | Initial email | Initial password |
| --- | --- | --- |
| Alex Morgan, Administrator | `alex.morgan@roomsense.example` | `RoomSense42` |
| Mira Chen, Operator | `mira.chen@roomsense.example` | `RoomSense42` |
| Sam Lee, Viewer | `sam.lee@roomsense.example` | `RoomSense42` |

A sample account leaves the preset list while deactivated or when its email or password changes. If you edited Alex’s email in an earlier build, use that saved address with the initial password. Existing profiles keep their original IDs. The old shared display name belongs to Alex.

The application support directory contains `roomsense-auth.json` with salted PBKDF2-HMAC-SHA256 verifiers for new or changed passwords along with roles, permissions, activation status, audit entries, session records and one optional remembered session reference. No password is written to application preferences. The files are local, editable and unencrypted. This is a single-process prototype, unsuitable for protecting real data.

## Manage users and access

Sign in as Alex and open **Users & access** in the sidebar.

- **Users** shows the directory and recent registrations. Select a count to filter, search by name, username, email or ID, then open a row for details. Changes use the same profiles as sign-in and **My profile**. Deactivation closes all sessions and keeps the history. Reactivation allows a fresh sign-in.
- **Add user** creates an account without asking the administrator to choose a password. To set the first password, sign out and use **Forgot password?** with the new email. Administrators can initiate a simulated recovery request. The administration screens never show the link.
- **Roles & permissions** lists everyone’s basic viewing and personal access. Use **Edit permissions** to adjust optional actions for all members of a role. Operators initially have room, threshold, device management and assignment, alert rule, export and diagnostic access. Viewers can acknowledge alerts for themselves. Export is off for Viewers by default. Only administrators can change connections, run shared simulation scenarios or manage accounts and roles. The Administrator role is protected and at least one administrator must remain active.
- **Sessions** opens with active sessions. Filter by status to include ended sessions. Revoke a single session here or select a user and choose **Revoke all**. A new installation includes an example session for Mira on another simulated desktop. Activity times reflect recorded authentication and session events. Closing the window without signing out can leave a session listed until expiry.
- **Audit history** records registrations and administrative changes by account ID. Search by person or event, filter by action or reverse the date order. Names reflect the current profile.

The [permission model](lib/features/users/domain/access.dart) controls navigation, named destinations and protected actions. Changing a signed-in account’s permissions rebuilds the workspace and closes open dialogs. Deactivation or revocation returns the affected session to sign-in. These checks operate inside one running simulation. Separate processes do not synchronise. A production backend must enforce authentication and authorisation on each request.

## Teacher preferences

Open **Teacher preferences** under Workspace, **My profile → Teaching profiles** or **Settings → Account → Teaching profiles**. Viewers, Operators and Administrators manage only their own profiles. The section uses the existing permission for personal preferences.

- **Customise template** starts from a standard lecture. **New profile** starts with a blank name. Save a separate configuration for each activity. The first saved profile is the default. The profile menu switches the active choice. Both the active profile and default survive relaunch. Removing an active profile selects the default, or the first remaining profile if you removed the default.
- **Comfort** sets temperature and humidity ranges, maximum CO₂ and noise, and the flexibility of these targets. Temperatures use the current display unit and are stored in Celsius. **Reset comfort** preserves other choices. Personal targets have no effect on alert thresholds, room settings or mandatory safety constraints.
- **Classroom** sets attendance, minimum seating, duration, availability, equipment and accessibility. A facility can be required or preferred. Moving an item between those groups updates both lists. Enter preferred places or choose locations already recorded in Rooms. Leave the start time open for a reusable profile, or pick a future date and time in the selected time zone. Optional setup time extends the required room interval before teaching begins. This prototype does not book rooms or check calendars.
- **Importance** compares all six pairs of environmental criteria. Choose which matters more and by how much. The simulated AHP preview updates the weights and flags conflicting choices. Review the highlighted comparisons or **Reset to equal importance**. A warning allows you to keep the draft as a saved profile.
- **Restore defaults** resets all three groups while keeping the name and description. **Save profile** or **⌘ S** / **Ctrl S** applies the draft. Escape asks before discarding changes. A failed save keeps the editor open for retry.

Each account has an unencrypted local file named `roomsense-teaching-<account ID>.json` in application support. Use sample information. Profiles work during simulated outages. Invalid files are left untouched and retried on request. The [teaching session](lib/features/teaching/application/teaching_session.dart) checks the authenticated grant on read and before publishing a write. Application-wide reset leaves these files intact.

The saved [profile](lib/features/teaching/domain/teaching_profile.dart) contains the original comparisons and requirements. The [preview](lib/features/teaching/domain/priorities.dart) uses reciprocal strengths of 1, 3, 5, 7 and 9 with a consistency warning above 10%. The recommendation prototype shares this preview. A future backend must verify inputs and recompute the weights independently.

## Room recommendations

1. Save a profile in **Teacher preferences**. Under **Workspace → Recommendations**, review the active profile or select another. **Adjust request** changes the classroom, comfort targets or comparisons for this request only. A flexible profile starts with tomorrow at 09:00 in the selected time zone. Set the date, time, duration and setup interval before searching.
2. **Find classrooms** evaluates a fresh observation from the shared simulation. **Refresh results** runs a new evaluation. New samples, a changed directory, an outage or an expired period can make previous results outdated. Returning from a room or chart restores the last result for the unchanged set of profiles.
3. **Decision tree** shows the rooms entering and leaving each stage. Follow a branch or use **Excluded → See checks** to see all outcomes, including unknowns. Each room leaves the tree once, at its first unsuccessful check. **Explain score** shows the observation times, target differences, weighted points and links to Rooms, Live monitoring and Analytics. Select **Compare** on two or more eligible cards to see their trade-offs.
4. **History** retains the last 20 successful evaluations for the signed-in account in `roomsense-recommendations-<account ID>.json` under application support. The local prototype stores these snapshots unencrypted. Use sample information. **View snapshot** preserves the original inputs, room metadata, readings, checks, weights and scores. Links to other sections use current room information. **Repeat request** evaluates the original inputs against fresh data. For an expired interval, choose a new time first.

### Simulation and scoring assumptions

- The [shared simulator](lib/features/telemetry/infrastructure/simulated_telemetry_repository.dart) supplies teaching inventory by room ID. Lab 204 and Library have open calendars. Conference A and Studio close daily from 12:00 to 14:00 UTC. Open Office has no calendar and Lounge is unavailable for teaching. These are sample schedules. New rooms without inventory or schedule data remain unconfirmed. There is no calendar service, booking or facility provider.
- The [eligibility checks](lib/features/recommendations/domain/evaluator.dart) require an active room, confirmed availability from setup through the end of teaching, sufficient seats, all mandatory facilities and accessibility features, and a matching location when required. An interval ending at the start of a closure or starting at its end is allowed. Location matching ignores case and surrounding spaces, uses any comma-separated choice and falls back to the room code if no location is recorded. Optional matches are reported separately. Unconfirmed times stay outside the ranking even when the profile allows tentative availability.
- Each of the four metrics needs connected, current, valid sources. A missing, failed, future or stale reading blocks a score. The shared freshness limit is five minutes. Room values average the current assigned channels. A critical individual reading under the existing illustrative telemetry bands blocks ranking even if the average is acceptable. Neither editable room alerts nor personal targets change this check. These demo bands cannot establish real-world safety. The tree is a sequence of checks. No machine learning, forecasting, approved production thresholds or Rust decision service is involved.
- The [AHP preview](lib/features/teaching/domain/priorities.dart) must have a consistency ratio at or below 10%. Weights use largest-remainder rounding to tenths of a percent so the displayed weights sum to 100%. A target match scores 100% compliance. Otherwise the demonstration uses `100 / (1 + distance / scale)`, with distance measured from the nearest preferred boundary or above the preferred ceiling. The scale uses the metric’s existing change limit multiplied by 0.5, 1 or 2 for close, balanced or flexible preferences. Each nonzero deviation scores at most 99.9%.
- Compliance is rounded to tenths of a percent. Multiply each displayed compliance percentage by its weight fraction and round to tenths of a point. The four contributions add up to the displayed score from 0 to 100. Equal scores share a rank, ordered by stable room ID. Only eligible rooms receive points. These comfort assumptions are for the interactive prototype.
- For a reproducible walkthrough, use **Healthy building**, a standard lecture and an interval away from the simulated closures. Switch to **Sensor issues** to investigate missing data or **Server offline** to test a failed refresh. The [evaluation and interface tests](test/features/recommendations) also cover archived rooms, critical channels, revocation, persistence, ties, stale results and failed writes.

## Manage rooms

Open **Rooms** from the sidebar. The summary filters by health. Search by name, code, location or device ID, filter for reading issues or disconnected devices, or sort by name, device count or latest reading. Select a room for its hour-long trends, assignments, threshold ranges and recent alerts.

- **Add room** accepts a unique name, an optional room code, type, location and description. A room can start without devices. Cancel or press Escape to discard a draft after confirmation.
- **Manage assignments** lists the simulated inventory. Select devices to assign them, or clear their checkboxes to release them. Moving a device from another room requires confirmation. When several sensors report the same metric, the room displays their mean and lists individual readings. Health checks evaluate each channel separately.
- **Edit thresholds** enables per-room warning and critical bands. Temperature and humidity have both lower and upper limits. CO₂ and noise have upper limits. RoomSense converts temperature entries back to Celsius before evaluation. Restoring defaults affects subsequent observations.
- **Compare rooms** shows current values, health, device availability and active alert counts. Select rooms and choose **Compare history** to carry the selection into Analytics. The room detail view also links to filtered Live monitoring and Analytics.
- **Remove room** asks for confirmation, unassigns its devices and retires its unique ID. Analytics still offers removed rooms. A new room with the same name receives a different ID.

The app saves room edits, changes of assignment, limit revisions and the simulation start time in `roomsense-rooms.json` in the application support directory. The simulator regenerates its rolling seven-day history using the room and limits in effect at each timestamp. Room configuration is separate from application preferences and the personal profile. **No rooms** and **No devices** temporarily hide data. An administrator can resume live simulation directly or by starting an edit. Other roles have read-only access during these previews. A failed write leaves the previous configuration in place.

## Manage devices

Open **Devices** and search by ID, name, measurement or room. Filter for devices that need attention, are unassigned or are inactive. **Device health** opens the fleet assessment for authorised users.

- Choose **Register device**, enter a name of up to 48 characters, select at least one measurement and optionally assign a room. The simulator allocates a stable ID, starting at `RS-13` on a fresh installation. Channels are fixed at registration.
- Use the room menu on a row to move or release the device. Confirm the change. The new room receives readings from the next observation. Earlier observations and alerts retain their original room.
- Open a row for last contact, capabilities, room and alerts. **Live readings** opens the assigned device’s channels. **History** opens its past alerts.
- **Deactivate device** stops new measurements and releases its room. Reactivating returns the device to **Unassigned**. Assign it again to resume room measurements.
- Registration and activation require device management permission. Assigning, moving or deactivating an assigned device also requires assignment permission. During an outage, refresh the inventory before editing.

Rooms and Devices share the same local change log. Older room files load directly and upgrade to version 2 on the next successful edit. Use a copy of the application support data if you plan to demonstrate an older build later.

## Investigate alerts and notifications

Open **Alerts** from the sidebar or use the toolbar bell for your notification centre. **Simulation mode → Sensor issues** demonstrates missing, outdated and failed channels and a disconnected device. Try **Server offline**, then **Retry**. Switch to **Healthy building** and back to **Live simulation** to compare resolved and recurring problems.

- **Active** shows ongoing conditions and totals by severity. Choose a severity, room or device to narrow the results. Open a row for its cause, captured measurements, original limit, lifecycle and relevant links. Select one or more rows to acknowledge them. Acknowledgement records your account and the time. The condition stays active until recovery, reassignment or a rule change ends it.
- **History** opens on resolved incidents. Use **Status** to include active ones. The selected date and time range includes incidents that overlapped the interval. From Analytics, the alert history control carries the displayed period, metric and single selected room. Live monitoring carries the current single room, device, sensor and measurement selections.
- **Rules** controls severity, minimum duration and recovery in seconds. A combined room and device rule takes priority, followed by device, room and default rules. Disabled rules also take precedence. **Edit thresholds** opens the same room editor used in Rooms. Restoring alert defaults leaves those thresholds intact.
- **Notifications** shows deliveries for the signed-in account. Opening one marks it read. Removing it keeps the underlying alert. Settings can suppress deliveries without interrupting detection. The desktop and sound labels describe simulated delivery only.

The [alert engine](lib/features/alerts/application/alert_engine.dart) evaluates completed acquisitions anywhere in the signed-in workspace. It imports completed threshold violations from available historical samples once, then follows the shared feed. Minimum duration and recovery are checked on each observation. The default environmental recovery time is 30 seconds. Switching simulation scenarios begins a new preview and can end a previous condition immediately. A missing reading does not establish recovery. A continuing incident has a single record, with at most one opening, escalation and recovery notification per account.

The [local store](lib/features/alerts/infrastructure/alert_store.dart) saves rules, records, acknowledgements and notification states in `roomsense-alerts.json` in the application support directory. The file is local and unencrypted. Rules and incidents belong to the workspace. Each account sees its own acknowledgements and notification history. Samples in an alert use the original units. The detail view keeps the original association and evidence when a room changes, even after the rolling analytics window expires. No background service runs while signed out or after exit.

## Monitor system health

Open **System health** in the sidebar. Health checks follow the shared refresh settings while you are signed in, even when another page is open. **Refresh health** checks the current scenario again. **Retry** restores the simulated link after an outage. A failed request marks health as unknown and timestamps the last known values.

- **Overview** shows the nine components, resource trends, successful check and sync times, active technical alerts and recent events. Select a service to investigate it or a resource to view its history. Simulated warnings start at 90% CPU, memory or storage use and 80°C CPU temperature.
- **Services** shows the Raspberry Pi, Rust process, Axum API, HTTP gateway, Mosquitto, ingestion worker, PostgreSQL, Cloudflare Tunnel and Arduino fleet. Follow related services to trace a fault. Select a device to see the same details as in Devices.
- **Performance** separates infrastructure metrics from room measurements. Select **1h**, **6h**, **24h** or **7d**. Hover, drag or focus the plot and use the arrow keys to inspect samples. Statistics skip missing values. Availability is the percentage of known checks that were operational or degraded. Unknown checks are excluded.
- **Events** supports text search, component and severity filters and time ordering. Select an entry to inspect the component. **Run diagnostics** evaluates the latest simulated report and records the check time, report time and suggested troubleshooting steps. Reopen an earlier run to compare results after recovery.

To demonstrate a failure, start with **Healthy building** in the toolbar and choose **PostgreSQL unavailable**. The gateway still accepts readings and MQTT still publishes them, but persistence stops. With **MQTT broker unavailable**, publication stops after acceptance. With **Ingestion worker stopped**, published messages accumulate. These cases leave gaps in measurement history. **Cloudflare Tunnel interrupted** stops remote sync while local collection continues. Choose **Infrastructure recovered** to resume normal processing and resolve technical alerts.

The [health simulator](lib/features/system_health/infrastructure/simulated_health.dart) supplies an initial seven days of nominal five-minute technical samples. The fleet history begins with the first observed inventory. The app keeps rolling performance history, up to 500 events and the last 25 diagnostic runs in memory for the signed-in session. Alert records use the separate persistent alert store.

Checks are read-only and use simulated values. RoomSense sends no commands and opens no direct infrastructure connections. A future [health data source](lib/features/system_health/domain/health.dart) should receive only the fields authorised for the current account through the RoomSense backend.

## My profile

Open the account menu at the bottom of the sidebar and choose **My profile**. You can also use **Settings → Account → My profile** or the **RoomSense** menu on macOS.

- **Edit profile** changes your name, username, email address, optional description and picture. Use the updated email for future sign-ins and recovery. Choose a PNG or JPEG up to 8 MB and 40 megapixels. **Save changes** updates the sidebar and account details. Cancel or press Escape to review unsaved changes before discarding them.
- **Preferences** opens the corresponding Settings tab. The display name is the same preference in both places. Clearing it or resetting Account settings restores the full name and preserves the rest of the profile.
- **Account security** checks the current password before changing it. The new password replaces the previous one and clears automatic sign-in for the next launch. Two-factor status is simulated. **Sessions** shows the current desktop session and previous activity.
- **Recent activity** shows timestamped changes and session events. Choose **View all** for up to 30 entries. The role and permissions come from the simulated workspace and are read-only.

RoomSense stores the editable profile, a resized PNG copy of the picture and simulated activity in `roomsense-profile-<account ID>.json` in the local application support directory. The file is unencrypted. Use sample information. The original picture can be moved or deleted after saving. If the file is malformed, the profile shows a warning and simulated defaults. If storage is unavailable, you can retry.

## Application settings

Select a tab below the Settings heading to open a category. The tabs stay visible while you scroll through its controls. In smaller windows, scroll horizontally or use the arrows at either end of the bar to reach more tabs.

RoomSense restores preferences from `roomsense-preferences.json` in the operating system’s application support directory before displaying the workspace. Changes save locally, even during simulated outages. Invalid fields fall back to their defaults. If a save fails, changes remain active in memory and **Retry** writes the latest preferences.

- **Appearance** controls light, dark or automatic mode, text size and reduced motion. **Language & region** offers English, French and automatic language selection with an English fallback. Date and time use system locale defaults unless overridden. Calendar ranges follow the selected time zone, including daylight-saving changes.
- **Measurements** controls precision and Celsius or Fahrenheit across all measurement views. Threshold checks and statistics use the original sensor values. Pressure units are saved for future hardware. The current devices report temperature, humidity, CO₂ and noise.
- **Monitoring** sets initial rooms, measurements, periods and refresh intervals. Temporary filters stay in their views. With automatic refresh off, the app requests one initial snapshot and provides manual refresh controls. Hiding outdated readings leaves alerts and historical data available.
- **Notifications** saves each account’s event, severity, delivery and Do Not Disturb rules. Use **Run test** to check delivery in the notification centre. No operating system alerts or sounds are emitted. **Connection** is available to administrators and simulates API access without network requests. Try `https://room.invalid/api` to simulate an unreachable endpoint or **Slow connection** with a one-second timeout. **Reset category** restores connection defaults.
- **Data & storage** controls the filename, separator, headings, gaps, display units and regional timestamps for CSV files. Clearing cached chart series preserves measurements. Resetting the simulation replaces its in-memory samples. Neither action deletes existing exports or preferences.
- **Account** shows the signed-in user and role, edits this account’s display name and links to **My profile**. **About** includes build, platform, project and licence information.

**Reset category** and **Reset all settings** ask for confirmation. They preserve measurements and exported files.

## Preview loading states

Choose **Simulation mode → Slow connection** in the toolbar to start a fresh two-second request. Switch between Overview, Live monitoring, Analytics, Rooms, Devices, Alerts and System health while it runs. The pages share a single snapshot. Refresh again to see existing readings stay visible. Use **Request error** to try a retry, **No rooms** or **No devices** to see empty collections, and **Live simulation** to resume normal timing.

To preview session restoration and profile loading too, start a separate run from the `desktop` directory. Replace `macos` with `windows` or `linux` on those platforms.

```sh
flutter run -d macos --dart-define=ROOMSENSE_SLOW_START=true
```

This opt-in run delays the session check, editable profile read, first teaching profile read and user directory request by two seconds each and starts telemetry in **Slow connection** mode. A remembered account opens the workspace directly after the check. Otherwise, sign in to see the workspace load. Preference restoration uses the actual local read time. Reduced motion and high contrast keep the placeholders static.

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
- The history button beside a chart title opens **Analytics** for that measurement and the last hour. History shows all contributing devices in the selected rooms. **Live readings** in Analytics returns to the current rooms and measurement. An archived-only selection stays in Analytics.

## Explore historical data

- Open **Analytics** and select a measurement. Choose one or more rooms and select **Done**. The date menu offers the last hour, six hours, 24 hours, seven days or custom calendar dates within the available history. Custom dates include both selected days in the chosen time zone. The chart header shows the actual time span covered by readings.
- Choose raw samples or interval averages on the chart. Hover over the legend to highlight a room. Use the same pointer and keyboard controls as Live monitoring. Select a mean to inspect the readings in that interval, or select a raw point to locate it in the room’s history.
- **Room comparison** uses raw samples. **Change** shows how each room’s mean differs from the preceding period when that history is available. The summary gives each received reading equal weight and uses population standard deviation. **In range** is the percentage classified as healthy by the shared thresholds. Missing samples do not count toward statistics.
- Select a room row to inspect that room or **View readings** to browse the full selection. Filter by condition, including missing packets, and page through the results. The dialog keeps the snapshot you opened.
- **Export CSV** opens the native Save dialog. It exports the chosen measurement, rooms and date range at full resolution, independent of the chart interval. By default, UTF-8 rows include UTC time, room, device and sensor identifiers, value, unit, condition and quality. Gaps have an empty value and missing quality. Rooms without the selected sensor have no rows. Offline exports use the last successful snapshot.

## Feature-first architecture

Each section owns its page in [lib/features](lib/features). The [app](lib/app) wires dependencies, applies the theme and hosts the desktop shell. The [section registry](lib/app/navigation/section.dart) connects each page to the sidebar, search, breadcrumbs and macOS menu. [Shared presentation](lib/shared/presentation) contains reusable widgets with no knowledge of the app shell or feature modules.

| Feature | Responsibility |
| --- | --- |
| [overview](lib/features/overview) | Summaries across rooms, devices and alerts |
| [monitoring](lib/features/monitoring) | Live comparisons, inspection, filters and display controls |
| [telemetry](lib/features/telemetry) | Shared rooms, devices, channels, measurement rules, simulated source and polling |
| [analytics](lib/features/analytics) | Historical exploration, statistics, comparisons and CSV export |
| [rooms](lib/features/rooms) | Room information, timed device assignments, threshold revisions and room comparisons |
| [devices](lib/features/devices) | Registration, activation, inventory, connectivity and assignment controls |
| [alerts](lib/features/alerts) | Alert conditions and notifications |
| [system_health](lib/features/system_health) | Infrastructure status, resource trends, service events and read-only diagnostics |
| [recommendations](lib/features/recommendations) | Eligibility checks, score explanations, comparison and account-specific history |
| [teaching](lib/features/teaching) | Personal comfort, classroom requirements, comparison previews and account-specific profiles |
| [users](lib/features/users) | Authentication, recovery, profiles, user administration, roles, sessions and audit history |
| [settings](lib/features/settings) | Application preferences |

### Inside a feature

Create a layer when it has a responsibility. The [users feature](lib/features/users) also supplies the existing simulated profile and illustrates the four layers.

| Layer | Owns | Dependencies within the feature |
| --- | --- | --- |
| Domain | Entities, rules and repository contracts | Plain Dart |
| Application | Use cases and coordination of reads and writes | Domain, plain Dart |
| Infrastructure | Simulated sources, future API adapters and data conversion | Domain contracts |
| Presentation | Flutter widgets, view state and formatting | Application and domain |

[RoomSenseApp.simulated](lib/app/roomsense_app.dart) checks the [simulated authentication repository](lib/features/users/infrastructure/simulated_authentication.dart) before mounting the desktop shell. Named sections such as `/rooms` and `/profile` also require a session. Each sign-in creates a [UserSession](lib/features/users/application/user_session.dart) and a fresh navigator. The app keeps the same telemetry repository across sessions. [ProfileService](lib/features/users/application/profile_service.dart) combines the assigned [account](lib/features/users/infrastructure/simulated_account_source.dart) with editable data from the injected [profile store](lib/features/users/infrastructure/local_profile_store.dart). [ProfileScope](lib/features/users/presentation/profile_controller.dart) shares the restored profile with the sidebar, Settings and dialogs above the navigator.

[SettingsController](lib/features/settings/presentation/settings_controller.dart) saves validated [preferences](lib/features/settings/domain/preferences.dart) through an injected [local store](lib/features/settings/infrastructure/local_preferences.dart). [SettingsScope](lib/features/settings/presentation/settings_scope.dart) shares one display formatter above the navigator. The shell applies monitoring defaults on launch and when the corresponding preference changes. [Notification policy](lib/features/settings/application/notification_policy.dart) is independent of the alert records.

The [room service](lib/features/rooms/application/room_service.dart) validates changes against the [directory](lib/features/rooms/domain/room_directory.dart) before it replaces the saved configuration. The [room projection](lib/features/rooms/application/room_projection.dart) assigns the simulator’s physical sensor channels to rooms for each interval. Reports, CSV exports and charts use this shared snapshot. The service checks the active session’s permissions for room and device writes.

The [desktop shell](lib/app/navigation/desktop_shell.dart) connects the workspace to one [telemetry feed](lib/features/telemetry/presentation/telemetry_feed.dart). The [simulator](lib/features/telemetry/infrastructure/simulated_telemetry_repository.dart) produces both time resolutions from the same sensor model. The [history report](lib/features/analytics/application/history_report.dart), [overview report](lib/features/overview/application/overview_report.dart) and [monitoring report](lib/features/monitoring/application/monitoring_report.dart) derive their views in plain Dart. The [CSV writer](lib/features/analytics/infrastructure/save_history_csv.dart) uses the desktop file selector and writes the selected report in chunks off the UI thread. The monitoring controller owns filters and the paused frame. Navigation restores the dashboard polling interval when monitoring leaves the foreground.

Supply a [TelemetryRepository](lib/features/telemetry/domain/environment.dart) through the existing `RoomSenseApp.overviewRepository` parameter to replace the simulator throughout the workspace. Provide sensor IDs and align each time series with its snapshot timestamps. Gaps use null values. Sources without a fine-grained timeline fall back to the dashboard series. The toolbar exposes scenario controls only for the simulated source.

To connect a backend later, implement [AuthenticationRepository](lib/features/users/domain/authentication.dart) in the users infrastructure layer and inject it when constructing the app. Keep transport details and [API payloads](../docs/contracts.md) in infrastructure.

### Extend a section

1. Register new destinations in the section registry. Keep feature-specific widgets and view state in its presentation folder.
2. Give each data set one owner. For example, Rooms and Overview should read the same room catalog. Wire a single implementation in the app and pass its public contract to both consumers. Avoid importing another feature's widgets or repository implementation.
3. Keep tests alongside the matching paths under `test/features/<feature>/`. Update the [shell tests](test/app/navigation/desktop_shell_test.dart) when a destination or its available actions change. The [session tests](test/features/users/application/user_session_test.dart) show how to substitute a repository without building a widget tree.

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
