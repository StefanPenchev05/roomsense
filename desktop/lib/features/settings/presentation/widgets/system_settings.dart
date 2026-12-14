import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode, kProfileMode;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:roomsense/features/users/presentation/profile_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../settings_scope.dart';
import 'setting_controls.dart';
import '../settings_services.dart';

class ConnectionSettings extends StatefulWidget {
  const ConnectionSettings({super.key});
  @override
  State<ConnectionSettings> createState() => _ConnectionSettingsState();
}

class _ConnectionSettingsState extends State<ConnectionSettings> {
  String? result;
  bool editing = false;
  bool testing = false;
  int? testedTimeout;
  Snapshot? testedSnapshot;
  Future<void> test() async {
    final services = SettingsServices.of(context);
    final prefs = context.prefs;
    final snapshot = services.feed.snapshot;
    setState(() {
      testing = true;
      result = null;
    });
    String message;
    try {
      final error = await services.testConnection(
        prefs.get(Pref.address),
        prefs.get(Pref.timeout),
      );
      message = error ?? 'Simulated connection successful';
    } catch (_) {
      message = 'Connection test unavailable';
    }
    if (mounted) {
      setState(() {
        testing = false;
        if (!editing) {
          result = message;
          testedSnapshot = snapshot;
          testedTimeout = prefs.get(Pref.timeout);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = SettingsServices.of(context).feed;
    final theme = Theme.of(context);
    return Column(
      children: [
        GroupCard(
          'Server connection',
          [
            TextPreference(
              'Backend API address',
              Pref.address,
              'Use an HTTP or HTTPS address without credentials, query or fragment.',
              onDirty: (dirty) => setState(() {
                editing = dirty;
                result = null;
              }),
            ),
            Pick('Connection timeout', Pref.timeout, {
              for (final n in Pref.timeout.choices!) n: '$n s',
            }, icon: LucideIcons.timer),
            const Toggle(
              'Automatic reconnection',
              Pref.reconnect,
              note: 'Retry failed requests during automatic refresh. Manual refresh remains available.',
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: testing || editing ? null : test,
                  icon: const Icon(LucideIcons.plug, size: 16),
                  label: Text(context.tr('Test connection')),
                ),
                if (result != null &&
                    testedTimeout == context.prefs.get(Pref.timeout))
                  ListenableBuilder(
                    listenable: feed,
                    builder: (context, _) => feed.snapshot != testedSnapshot
                        ? const SizedBox.shrink()
                        : Semantics(
                            liveRegion: true,
                            child: Text(
                              context.tr(result!),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                  ),
              ],
            ),
          ],
          description: 'Simulation only. RoomSense tests the applied address locally and sends no network requests.',
        ),
        gap,
        ListenableBuilder(
          listenable: feed,
          builder: (context, _) {
            final data = feed.snapshot;
            final status = feed.failed
                ? feed.timedOut
                      ? 'Connection timed out'
                      : 'Request failed'
                : data == null
                ? 'Connecting…'
                : data.interruption ?? 'Connected';
            Widget value(Widget child) => feed.initialLoading
                ? const Skeleton(
                    'Connecting…',
                    child: SkeletonBar(width: 96, height: 14),
                  )
                : child;
            Widget last(DateTime? time) => time == null
                ? value(Text(context.tr('Never')))
                : Text(context.display.timestamp(time));
            Widget availability(bool? available) => value(
              Text(
                context.tr(
                  feed.failed || available == null
                      ? 'Unknown'
                      : available
                      ? 'Available'
                      : 'Unavailable',
                ),
              ),
            );
            return GroupCard('Simulated infrastructure', [
              SettingRow(
                'Connection status',
                Text(
                  context.tr(status),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color:
                        (status == 'Connected'
                                ? Condition.healthy
                                : Condition.warning)
                            .ink(context),
                  ),
                ),
              ),
              SettingRow(
                'Last successful connection',
                last(feed.lastConnection),
              ),
              SettingRow('Last successful sync', last(feed.lastSync)),
              SettingRow(
                'Raspberry Pi',
                value(
                  Text(
                    context.tr(
                      data == null || feed.failed
                          ? 'Unknown'
                          : data.piOnline
                          ? 'Online'
                          : 'Offline',
                    ),
                  ),
                ),
              ),
              SettingRow(
                'Backend',
                value(
                  Text(
                    context.tr(
                      data == null || feed.failed
                          ? 'Unknown'
                          : data.backendStatus,
                    ),
                  ),
                ),
              ),
              SettingRow(
                'PostgreSQL',
                availability(
                  data == null || !data.piOnline
                      ? null
                      : !data.issues.contains(SystemFault.database),
                ),
              ),
              SettingRow(
                'Cloudflare Tunnel',
                availability(
                  data == null || !data.piOnline
                      ? null
                      : !data.issues.contains(SystemFault.tunnel),
                ),
              ),
              SettingRow('Remote API', availability(data?.remoteAvailable)),
            ]);
          },
        ),
      ],
    );
  }
}

class StorageSettings extends StatefulWidget {
  const StorageSettings({super.key});
  @override
  State<StorageSettings> createState() => _StorageSettingsState();
}

class _StorageSettingsState extends State<StorageSettings> {
  Future<void> _clear(bool simulation) async {
    final services = SettingsServices.of(context);
    final confirmed = await confirmAction(
      context,
      simulation ? 'Reset simulated data?' : 'Clear chart cache?',
      simulation
          ? 'This restarts the simulation and replaces the current seven days of sample history. Your settings and exports will stay intact.'
          : 'Only calculated chart series will be removed. Measurements, exports and preferences will stay intact.',
      simulation ? 'Reset' : 'Clear',
    );
    if (!confirmed || !mounted) return;
    if (simulation) {
      services.resetSimulation?.call();
    } else {
      services.clearCache();
    }
    setState(() {});
    feedback(
      context,
      simulation ? 'Simulation restarted' : 'Chart cache cleared',
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = SettingsServices.of(context);
    final feed = services.feed;
    return Column(
      children: [
        ListenableBuilder(
          listenable: feed,
          builder: (context, _) {
            final snapshot = feed.snapshot;
            return GroupCard('Local data', [
              SettingRow(
                'Preferences',
                Text(context.tr('Local JSON file')),
                note: 'Saved on this computer independently of the server.',
              ),
              SettingRow(
                'Temporary chart cache',
                TextButton(
                  onPressed: () => _clear(false),
                  child: Text(context.tr('Clear cache')),
                ),
                note: context.tr('Cached chart intervals in memory · {n}', {
                  'n': services.cachedPlots(),
                }),
              ),
              if (context.can(Permission.system))
                SettingRow(
                  'Simulated data',
                  TextButton(
                    onPressed: services.resetSimulation == null
                        ? null
                        : () => _clear(true),
                    child: Text(context.tr('Reset simulation')),
                  ),
                  note: snapshot == null
                      ? context.tr(
                          feed.failed ? 'Unavailable' : 'Loading measurements…',
                        )
                      : context.tr('{n} rooms · {t} timestamps in memory', {
                          'n': snapshot.rooms.length,
                          't': snapshot.timestamps.length,
                        }),
                ),
            ]);
          },
        ),
        gap,
        if (context.can(Permission.export))
          const GroupCard(
            'CSV export',
            [
              Pick('Default filename', Pref.exportName, {
                'dated': 'Metric and date',
                'metric': 'Metric only',
              }, icon: LucideIcons.fileText),
              Pick('Column separator', Pref.delimiter, {
                ',': 'Comma',
                ';': 'Semicolon',
                '\t': 'Tab',
              }),
              Toggle('Include column headings', Pref.csvHeader),
              Toggle(
                'Include missing readings',
                Pref.csvGaps,
                note: 'Missing measurements have an empty value.',
              ),
              Toggle(
                'Use display units and precision',
                Pref.csvDisplay,
                note: 'When off, exports keep original sensor units and precision.',
              ),
              Toggle(
                'Use regional timestamps',
                Pref.csvRegional,
                note: 'When off, timestamps use ISO 8601 in UTC.',
              ),
            ],
            description: 'Analytics asks where to save each file. These choices apply to future exports.',
          ),
      ],
    );
  }
}

class AccountSettings extends StatelessWidget {
  const AccountSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final profile = ProfileScope.of(context);
    final user = profile.data?.info;
    Widget value(Widget child) => profile.initialLoading
        ? const Skeleton(
            'Loading profile…',
            child: SkeletonBar(width: 120, height: 14),
          )
        : child;
    return GroupCard(
      'Account',
      [
        SettingRow(
          'Signed in as',
          value(Text(user?.fullName ?? context.tr('Profile unavailable'))),
        ),
        SettingRow(
          'Role',
          value(Text(context.tr(profile.account?.owner.role ?? 'Unknown'))),
        ),
        if (profile.initialLoading)
          const SettingRow(
            'Display name',
            Skeleton(
              'Loading profile…',
              child: SkeletonBar(width: 275, height: 42, radius: 10),
            ),
          )
        else if (user != null)
          TextPreference(
            'Display name',
            Pref.name,
            'Use up to 48 characters.',
            hint: user.fullName,
          ),
        SettingRow(
          'Personal information and security',
          OutlinedButton.icon(
            onPressed: SettingsServices.of(context).openProfile,
            icon: const Icon(LucideIcons.circleUser, size: 16),
            label: Text(context.tr('My profile')),
          ),
        ),
        SettingRow(
          'Teacher preferences',
          OutlinedButton.icon(
            onPressed: SettingsServices.of(context).openTeaching,
            icon: const Icon(LucideIcons.graduationCap, size: 16),
            label: Text(context.tr('Teaching profiles')),
          ),
        ),
      ],
      description: 'This display name is shared with your profile. Leave it empty to use your full name.',
    );
  }
}

class AboutSettings extends StatefulWidget {
  const AboutSettings({super.key});
  @override
  State<AboutSettings> createState() => _AboutSettingsState();
}

class _AboutSettingsState extends State<AboutSettings> {
  static const repository = 'https://github.com/StefanPenchev05/roomsense';
  // A desktop platform channel may never answer when the plugin is missing.
  late final package = PackageInfo.fromPlatform().timeout(
    const Duration(seconds: 5),
  );
  Future<void> open() async {
    try {
      if (await launchUrl(
        Uri.parse(repository),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      feedback(
        context,
        'Couldn’t open the browser. Copy the project link instead.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GroupCard('About RoomSense', [
      Row(
        children: [
          Image.asset('assets/images/mark.png', width: 54, height: 54),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('RoomSense', style: theme.textTheme.titleLarge),
                Text(
                  context.tr(
                    'Desktop monitoring for connected rooms and indoor environmental sensors.',
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
      FutureBuilder(
        future: package,
        builder: (context, state) {
          final info = state.data;
          return SettingRow(
            'Version',
            state.connectionState != ConnectionState.done
                ? const Skeleton('Loading…', child: SkeletonBar(width: 78))
                : Text(
                    info == null
                        ? context.tr('Unavailable')
                        : '${info.version} (${info.buildNumber})',
                  ),
          );
        },
      ),
      SettingRow(
        'Build',
        Text(
          context.tr(
            kReleaseMode
                ? 'Release'
                : kProfileMode
                ? 'Profile'
                : 'Debug',
          ),
        ),
      ),
      SettingRow('Operating system', Text(Platform.operatingSystemVersion)),
      SettingRow('Environment', Text(context.tr('Simulated development'))),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinkButton(context.tr('Project repository'), open),
          const SelectableText(repository),
        ],
      ),
      SettingRow(
        'Third-party software',
        TextButton(
          onPressed: () =>
              showLicensePage(context: context, applicationName: 'RoomSense'),
          child: Text(context.tr('View licences')),
        ),
      ),
    ]);
  }
}
