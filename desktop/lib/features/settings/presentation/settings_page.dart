import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'settings_controller.dart';
import 'settings_scope.dart';
import 'widgets/display_settings.dart';
import 'widgets/monitoring_settings.dart';
import 'widgets/setting_controls.dart';
import 'widgets/settings_tabs.dart';
import 'widgets/system_settings.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.initialGroup = SettingsGroup.appearance});
  final SettingsGroup initialGroup;
  static const title = 'Application settings';

  Future<void> _reset(BuildContext context, [SettingsGroup? group]) async {
    final all = group == null;
    final ok = await confirmAction(
      context,
      all ? 'Reset all settings?' : 'Reset this category?',
      all
          ? 'This restores every preference on this computer. Your measurements and exported files will stay intact.'
          : 'Only the current category will return to its defaults. Other preferences will stay intact.',
      'Reset',
    );
    if (ok && context.mounted) {
      context.settings.reset(group);
      feedback(context, 'Defaults restored');
    }
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = context.settings.state;
    final info = switch (state) {
      SaveState.saved => 'Changes saved',
      SaveState.saving => 'Saving…',
      SaveState.recovered => 'Invalid preferences were replaced with defaults.',
      SaveState.unavailable => 'Couldn’t load local settings. Using defaults.',
      SaveState.failed => 'Changes apply for this session. Saving failed.',
    };
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.tr('Settings'),
            style: theme.textTheme.headlineMedium,
          ),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  state == SaveState.saved
                      ? LucideIcons.circleCheck
                      : LucideIcons.info,
                  size: 15,
                  color: state == SaveState.saved
                      ? Condition.healthy.ink(context)
                      : colors.outline,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      context.tr(info),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
            if (state == SaveState.failed)
              TextButton(
                onPressed: context.settings.retry,
                child: Text(context.tr('Retry')),
              ),
            OutlinedButton(
              onPressed: () => _reset(context),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colors.outlineVariant),
                foregroundColor: colors.onSurfaceVariant,
                backgroundColor: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(context.tr('Reset all settings')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _content(BuildContext context, SettingsGroup section, double inset) {
    final pane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (section) {
          SettingsGroup.appearance => const AppearanceSettings(),
          SettingsGroup.region => const RegionSettings(),
          SettingsGroup.measurements => const MeasurementSettings(),
          SettingsGroup.monitoring => const MonitoringSettings(),
          SettingsGroup.notifications => const NotificationSettings(),
          SettingsGroup.connection => ConnectionSettings(
            key: ValueKey(context.prefs.get(Pref.address)),
          ),
          SettingsGroup.storage => const StorageSettings(),
          SettingsGroup.account => const AccountSettings(),
          SettingsGroup.about => const AboutSettings(),
        },
        if (section != SettingsGroup.about)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextButton.icon(
                onPressed: () => _reset(context, section),
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: Text(context.tr('Reset category')),
              ),
            ),
          ),
      ],
    );

    return SingleChildScrollView(
      key: ObjectKey(section),
      primary: false,
      padding: EdgeInsets.fromLTRB(inset, 6, inset, 22),
      child: pane,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = SettingsGroup.values
        .where(
          (g) =>
              g != SettingsGroup.connection || context.can(Permission.system),
        )
        .toList();
    final inset = MediaQuery.sizeOf(context).width > 1050 ? 28.0 : 16.0;
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: DefaultTabController(
          length: groups.length,
          initialIndex: groups.contains(initialGroup)
              ? groups.indexOf(initialGroup)
              : 0,
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(inset, 22, inset, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    const SizedBox(height: 16),
                    SettingsTabs(groups: groups),
                  ],
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final tabs = DefaultTabController.of(context);
                    return ListenableBuilder(
                      listenable: tabs,
                      builder: (context, _) =>
                          _content(context, groups[tabs.index], inset),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
