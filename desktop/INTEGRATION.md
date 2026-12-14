# RoomSense desktop integration review

Reviewed on 14 December 2026 against `main` at `7387cca`. The prototype runs entirely on simulated data. The [desktop guide](README.md) includes native build commands, demonstration accounts, scenarios and local storage details.

## Findings and changes

| Finding | Resolution |
| --- | --- |
| The inventory offered inspection but still showed a placeholder. The simulator generated channels only for the original twelve devices. | Devices now supports registration with selected capabilities, search, filters, assignment, deactivation and reactivation. Only active assignments contribute new room measurements. |
| A separate device list would lose the room and limits in force at observation time. | The existing room journal also records device events. One projection produces live and historical samples. Moving or retiring a device closes its previous assignment. Old readings, CSV rows and alert evidence retain their associations. |
| A connected device that stopped reporting could appear online in one view and silent in another. | A shared contact-time check distinguishes online, offline, no response, unknown and inactive. Device status has a text label and an icon or indicator. Empty previews and unavailable inventory restrict edits. |
| Investigating a device or changing between live and historical charts required rebuilding filters. The room browser lost search context after opening a room. | Device details link to live readings and alert history. Chart links carry room and metric into the last hour of Analytics. The return link uses current rooms, excluding archived ones. The room browser restores its state. |
| Revoked sessions could still list personal sessions. A queued directory edit could inherit a replacement session’s authority. | Invalid grants return no session list. Directory writes check the initiating grant after restoration. The shell releases its permission callback when replaced or disposed. Device management and assignment have independent permission checks. |
| Whole-file CSV assembly duplicated the output in memory. | The file writer flushes batches of about 65,536 UTF-16 code units between complete rows, with the existing off-thread export and file selection flow. The report still occupies memory. |
| macOS exposed some icon buttons without accessible names. | Toolbar, compact sign-out, monitoring, history and device actions now expose explicit localised names. Repeated device controls include the ID. |

## Workflow evidence

The suite combines widget interaction, domain tests, simulated sessions and temporary-file round trips. Each workflow spans several checks. Native coverage is listed separately.

| Workflow | Evidence |
| --- | --- |
| Environmental investigation | [Access](test/features/users/presentation/access_page_test.dart), [navigation](test/app/navigation/desktop_shell_test.dart), [device investigation](test/features/devices/presentation/workspace_test.dart) and [history](test/features/analytics/application/history_report_test.dart) cover sign-in, Overview, room and sensor selection, linked charts and CSV contents. |
| Room and device management | [Lifecycle tests](test/features/devices/application/device_lifecycle_test.dart) create a room and partial-capability device, change limits, move, deactivate, archive, reload, reactivate and check the gap. Tests also cover legacy logs, failed writes, session changes and multi-chunk CSV output. |
| Alerts and notifications | [Detection and delivery](test/features/alerts/alert_engine_test.dart) and [alert interactions](test/features/alerts/alerts_page_test.dart) cover violations, suppression, account-specific delivery, investigation, acknowledgement, recovery and retained evidence. Missing observations alone cannot establish recovery. |
| Infrastructure | [Health checks](test/features/system_health/health_test.dart) and [System health UI](test/features/system_health/system_health_page_test.dart) exercise server, backend, database, broker, ingestion, tunnel and device faults, cached information, related incidents and recovery. |
| Authentication and administration | [Accounts](test/features/users/application/authentication_test.dart), [profiles](test/features/users/presentation/profile_page_test.dart) and [administration](test/features/users/application/administration_test.dart) cover registration, authentication failures, edits, password change and reset, restored sessions, expiry, privilege restrictions, role changes, deactivation, revocation and sign-out. |
| Preferences | [Preference storage](test/features/settings/preferences_test.dart), [Settings](test/features/settings/settings_page_test.dart) and the account tests cover restoration, units, regional time and dates, polling, appearance and personal delivery policy. |
| Feedback and availability | [Loading tests](test/app/loading_test.dart) and [inventory tests](test/features/devices/presentation/workspace_test.dart) cover loading, timeout, late responses, retry, empty collections, inaccessible actions and updates that retain existing content. |

## Visual and platform checks

- Reviewed 18 Flutter renders in each appearance, including all nine sidebar destinations, Profile, sign-in, registration, recovery, demo mail, password reset, device registration, compact French inventory and ultrawide monitoring. Retained the existing layout, typography, cards, charts, controls and status colours. Device rows reflow at small sizes, and the shared skeleton respects reduced motion and high contrast.
- Reviewed English and French labels, regional values, keyboard controls, chart descriptions, form feedback and focus. The compact inventory tests use enlarged French text, keyboard cancellation and read-only access. A static check found no missing French entries for literal translation calls or the new device strings. Dynamic content, all language combinations and every assistive technology remain outside that check.
- [Resize tests](test/app/navigation/desktop_resize_test.dart) exercised 1280 × 800, 1440 × 900, 1920 × 1080, 2560 × 1440, 3440 × 1440 and 3840 × 2160, plus compact sizes. They change dimensions during a session and sample 1×, 1.25×, 1.5× and 2× scaling. These use Flutter platform variants for macOS, Windows and Linux.
- All 223 baseline tests passed before integration. **All 237 tests passed after integration**, including 14 additional tests or platform cases. Flutter analysis, Dart formatting and Git whitespace checks passed. No dependencies were added.
- Flutter 3.50.3 built the universal release on **macOS 27.0.1 on Apple silicon**. An isolated copy with a separate bundle identifier exercised demo sign-in, registering RS-13 in Lab 204, device details, live temperature and humidity, the filtered Analytics view and fullscreen entry. A subsequent build verified the updated toolbar names through macOS accessibility. Widget tests verify per-device and chart labels. The original debug app and its account data were kept separate.
- File-provider metadata in the build directory interfered with strict signature verification. The local archive was staged outside that directory, stripped of extended attributes and signed ad hoc with the release entitlements. The extracted app passed deep, strict signature verification. Distribution signing and notarisation remain outstanding.
- Native Windows, Linux, Intel execution, physical display changes, the full fullscreen return path, native save-panel completion, a complete screen-reader walkthrough and an exhaustive contrast audit remain unverified. CSV bytes were checked against generated rows in temporary files.

## Performance and cleanup

A local Flutter test timed the simulator with the standard six rooms and twelve devices. After an initial 29 ms snapshot, 240 sequential fetches advanced the simulated clock by five seconds each. Median fetch time was 7 ms and the 95th percentile was 9 ms. Resident memory sampled every 40 fetches ranged from 181 to 185 MiB and ended at 182 MiB. No progressive rise was evident in that run.

The seven-day temperature report contained 30,246 observations. Report construction took 11 ms and the writer produced 2,999,479 bytes in 97 ms. An earlier whole-file run took 102 ms and showed a 9 MiB increase in resident memory across the write. Timing and heap collection vary between runs. The reliable improvement is bounded text buffering. These measurements exclude the native picker and isolate startup.

The workspace uses one polling feed, cancels polling and expiry timers on disposal and discards late results. Monitoring changes the polling interval only while active. Review covered repeated navigation, chart interaction, paused readings, logout and failed reads. The short probe measures data processing. Native cold start, frame timing, long-duration leak detection and large deployments still need profiling.

## Architecture, security and next steps

The feature-first structure remains in place. Device specifications and inventory filtering are plain Dart. The room service validates and persists a single ordered change log before publishing the replacement directory. Telemetry supplies both time resolutions. Reports consume the same snapshot. Presentation coordinates dialogs and navigation through existing scopes. The simulated directory and local stores remain single-process.

No production credentials were identified in the reviewed desktop code. Sample passwords are public. New local credentials use salted verifiers. Profiles and delivery choices are account-specific, while general display preferences and the building simulation are shared on this installation. The files are editable and unencrypted. Remembered access uses a local session reference. Recovery links are available inside the app, and notifications and diagnostic results are simulated. Use disposable data only.

1. Agree on identity, authorisation and data ownership first. Integrate through `AuthenticationRepository` and `SessionAccess`. Require server enforcement for each operation and export, secure credential storage, verified recovery, session expiry and revocation, redacted auditing and a clear separation of user and installation settings.
2. Reconcile [the existing design](../docs/contracts.md) with the desktop models. Confirm durable device and sensor IDs, observation and reception times, units, missing values, ordering, duplicates, effective assignment times and limit revisions. Define concurrent edit handling, archival and retention. The local rolling simulation regenerates history and cannot act as a durable measurement archive.
3. Decouple management commands from the shell’s concrete simulator when a service is available. Replace whole-snapshot polling behind `TelemetryRepository` with appropriate bounded history queries and incremental live updates. Account for gaps, cancellation, reconnects, stale caches and slow consumers. Use `HealthSource` for service observations and establish ownership of alert detection, acknowledgements and notification delivery.
4. Add native CI on all target operating systems, exercise display changes and accessibility tools, and profile release startup, frame times, long sessions and larger exports. Validate actual hardware measurement capabilities and calibration before interpreting simulated values as real environmental data.
