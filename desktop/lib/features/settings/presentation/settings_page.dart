import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'settings_controller.dart';
import 'settings_scope.dart';
import 'widgets/setting_controls.dart';
import 'widgets/display_settings.dart';
import 'widgets/monitoring_settings.dart';
import 'widgets/system_settings.dart';

const _icons = {
  SettingsGroup.appearance: LucideIcons.palette,
  SettingsGroup.measurements: LucideIcons.ruler,
  SettingsGroup.region: LucideIcons.globe,
  SettingsGroup.monitoring: LucideIcons.activity,
  SettingsGroup.notifications: LucideIcons.bell,
  SettingsGroup.connection: LucideIcons.server,
  SettingsGroup.storage: LucideIcons.database,
  SettingsGroup.account: LucideIcons.circleUser,
  SettingsGroup.about: LucideIcons.info,
};

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  static const title = 'Application settings';
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  SettingsGroup section = SettingsGroup.appearance;
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(SettingsGroup? value) {
    if (value == null) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => section = value);
  }

  Future<void> _reset([SettingsGroup? group]) async {
    final all = group == null;
    final ok = await confirmAction(
      context,
      all ? 'Reset all settings?' : 'Reset this category?',
      all
          ? 'This restores every preference on this computer. Your measurements and exported files will stay intact.'
          : 'Only the current category will return to its defaults. Other preferences will stay intact.',
      'Reset',
    );
    if (ok && mounted) {
      context.settings.reset(group);
      feedback(context, 'Defaults restored');
    }
  }

  @override
  Widget build(BuildContext context) {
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
                onPressed: () => _reset(section),
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: Text(context.tr('Reset category')),
              ),
            ),
          ),
      ],
    );
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? colors.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width > 1050 ? 28 : 16,
            vertical: 22,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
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
                            onPressed: () => _reset(),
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
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, bounds) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(14) / 14;
                      if (bounds.maxWidth < 760 * scale) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ChoiceButton<SettingsGroup>(
                                label: context.tr(section.label),
                                hint: context.tr('Settings category'),
                                icon: _icons[section]!,
                                selected: section,
                                choices: {
                                  for (final group in SettingsGroup.values)
                                    group: context.tr(group.label),
                                },
                                onSelect: _select,
                              ),
                            ),
                            gap,
                            pane,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 222 * scale,
                            child: Panel(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                children: [
                                  for (final item in SettingsGroup.values) ...[
                                    if ([
                                      SettingsGroup.monitoring,
                                      SettingsGroup.account,
                                    ].contains(item))
                                      const Divider(height: 17),
                                    _CategoryButton(
                                      item,
                                      section == item,
                                      () => _select(item),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(child: pane),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton(this.item, this.selected, this.action);
  final SettingsGroup item;
  final bool selected;
  final VoidCallback action;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        borderRadius: BorderRadius.circular(10),
        color: selected ? colors.primaryContainer : colors.surface,
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            key: ValueKey(item),
            borderRadius: BorderRadius.circular(10),
            onTap: action,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Icon(_icons[item], size: 17, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr(item.label),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: color,
                        fontSize: 13.5,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
