import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../profile_controller.dart';

class ProfileCard extends StatelessWidget {
  const ProfileCard(
    this.title,
    this.children, {
    super.key,
    this.trailing,
    this.note,
  });
  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final String? note;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 7),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelTitle(context.tr(title), trailing: trailing),
        if (note != null) ...[
          const SizedBox(height: 6),
          Text(context.tr(note!), style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 10),
        for (final (index, row) in children.indexed) ...[
          if (index != 0) const Divider(),
          row,
        ],
      ],
    ),
  );
}

class ProfileRow extends StatelessWidget {
  const ProfileRow(this.icon, this.title, this.value, {super.key, this.action});
  final IconData icon;
  final String title, value;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = Text(context.tr(title), style: theme.textTheme.bodyMedium);
    final detail = Text(
      value,
      style: theme.textTheme.titleSmall?.copyWith(fontSize: 13.5),
    );
    return InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 16, color: colors.outline),
            const SizedBox(width: 11),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final compact =
                      bounds.maxWidth <
                      320 * MediaQuery.textScalerOf(context).scale(14) / 14;
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [name, const SizedBox(height: 3), detail],
                    );
                  }
                  return Row(
                    children: [
                      Flexible(fit: FlexFit.tight, flex: 4, child: name),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 6,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: detail,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: 8),
              Icon(LucideIcons.chevronRight, size: 16, color: colors.outline),
            ],
          ],
        ),
      ),
    );
  }
}

class AccountDetails extends StatelessWidget {
  const AccountDetails(this.account, this.data, {super.key});
  final Account account;
  final ProfileRecord data;
  @override
  Widget build(BuildContext context) {
    return ProfileCard('Account details', [
      ProfileRow(LucideIcons.userRound, 'Full name', data.info.fullName),
      ProfileRow(LucideIcons.mail, 'Email address', data.info.email),
      ProfileRow(LucideIcons.hash, 'Account ID', account.id),
      ProfileRow(
        LucideIcons.calendarDays,
        'Created',
        context.display.date(account.created),
      ),
      ProfileRow(
        LucideIcons.clock3,
        'Last login',
        context.display.timestamp(data.latest(ProfileEvent.login)!),
      ),
      ProfileRow(
        LucideIcons.keyRound,
        'Permissions',
        context.tr('View permissions'),
        action: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.tr('Permissions')),
            scrollable: true,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr(
                    'Your role and permissions are assigned by the workspace.',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                for (final permission in {
                  ...account.permissions,
                  for (final p in Permission.values)
                    if (context.can(p)) p.label,
                })
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.check,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(child: Text(context.tr(permission))),
                      ],
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.tr('Close')),
              ),
            ],
          ),
        ),
      ),
    ]);
  }
}

class PreferenceLinks extends StatelessWidget {
  const PreferenceLinks(this.open, this.onTeaching, {super.key});
  final VoidCallback onTeaching;
  final ValueChanged<SettingsGroup> open;
  @override
  Widget build(BuildContext context) {
    final p = context.prefs;
    final language = switch (p.get(Pref.language)) {
      'fr' => 'Français',
      'en' => 'English',
      _ => context.tr('System default'),
    };
    final theme = switch (p.get(Pref.theme)) {
      'dark' => 'Dark',
      'light' => 'Light',
      _ => 'Automatic',
    };
    final zone = p.get(Pref.zone);
    final delivery = !p.get(Pref.enabled)
        ? 'Off'
        : p.get(Pref.quiet)
        ? 'Do Not Disturb'
        : 'On';
    return ProfileCard('Preferences', [
      if (context.can(Permission.preferences))
        ProfileRow(
          LucideIcons.graduationCap,
          'Teacher preferences',
          context.tr('Teaching profiles'),
          action: onTeaching,
        ),
      ProfileRow(
        LucideIcons.palette,
        'Appearance',
        context.tr(theme),
        action: () => open(SettingsGroup.appearance),
      ),
      ProfileRow(
        LucideIcons.ruler,
        'Measurements',
        '${p.get(Pref.temperature)} · ${p.get(Pref.pressure)}',
        action: () => open(SettingsGroup.measurements),
      ),
      ProfileRow(
        LucideIcons.globe,
        'Language & region',
        zone == 'system'
            ? language
            : '$language · ${zone.replaceAll('_', ' ')}',
        action: () => open(SettingsGroup.region),
      ),
      ProfileRow(
        LucideIcons.bell,
        'Notifications',
        context.tr(delivery),
        action: () => open(SettingsGroup.notifications),
      ),
    ]);
  }
}
