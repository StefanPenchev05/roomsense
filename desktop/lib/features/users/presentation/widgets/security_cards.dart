import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show feedback;
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../auth/change_password.dart';
import '../profile_controller.dart';
import 'account_cards.dart';

Future<void> confirmSecurityChange(
  BuildContext context,
  ProfileEvent event,
) async {
  final model = ProfileScope.of(context);
  final (title, details, action) = switch (event) {
    ProfileEvent.enabled => (
      'Enable two-factor authentication?',
      'This only updates the simulated status. No verification code will be requested.',
      'Simulate enabling',
    ),
    ProfileEvent.disabled => (
      'Disable two-factor authentication?',
      'This only updates the simulated status. No verification code will be requested.',
      'Simulate disabling',
    ),
    ProfileEvent.logout => (
      'Sign out?',
      'End this simulated session on this computer. Your saved profile and preferences will remain available.',
      'Sign out',
    ),
    _ => throw ArgumentError.value(event),
  };
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(context.tr(title)),
      content: Text(context.tr(details)),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.tr(action)),
        ),
      ],
    ),
  );
  if (!context.mounted || confirmed != true) return;
  if (event == ProfileEvent.logout) {
    ScaffoldMessenger.of(context).clearSnackBars();
  }
  final ok = await model.change(event);
  if (!context.mounted) return;
  if (!ok) {
    feedback(context, 'Couldn’t save account changes. Try again.');
  } else if (event != ProfileEvent.logout) {
    feedback(context, 'Simulation updated');
  }
}

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = context.tr('Sign out');
    final onPressed = ProfileScope.of(context).busy
        ? null
        : () => confirmSecurityChange(context, ProfileEvent.logout);
    if (compact) {
      return IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(LucideIcons.logOut, semanticLabel: label),
      );
    }
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      icon: const Icon(LucideIcons.logOut, size: 16),
      label: Text(label),
    );
  }
}

class SecurityCard extends StatelessWidget {
  const SecurityCard(this.data, {super.key});
  final ProfileRecord data;
  @override
  Widget build(BuildContext context) {
    final changed = data.latest(ProfileEvent.password);
    final second = data.twoFactor;
    final count = AccessScope.of(context)?.access?.personalSessions.length ?? 1;
    final busy = ProfileScope.of(context).busy;
    return ProfileCard(
      'Account security',
      [
        ProfileRow(
          LucideIcons.keyRound,
          'Change password',
          changed == null
              ? context.tr('Not set')
              : context.tr('Changed {date}', {
                  'date': context.display.date(changed),
                }),
          action: busy ? null : () => changePassword(context),
        ),
        ProfileRow(
          LucideIcons.shieldCheck,
          'Two-factor authentication',
          context.tr(second ? 'Enabled' : 'Disabled'),
          action: busy
              ? null
              : () => confirmSecurityChange(
                  context,
                  second ? ProfileEvent.disabled : ProfileEvent.enabled,
                ),
        ),
        ProfileRow(
          LucideIcons.monitor,
          'Sessions',
          count == 1
              ? context.tr('1 active session')
              : context.tr('Active sessions · {0}', {'0': count}),
          action: () => _showHistory(context, data.activity, sessions: true),
        ),
      ],
      note:
          'Simulated account. These actions have no effect on a real account.',
    );
  }
}

class ActivityCard extends StatelessWidget {
  const ActivityCard(this.items, {super.key});
  final List<Activity> items;
  @override
  Widget build(BuildContext context) => ProfileCard(
    'Recent activity',
    [for (final item in items.take(5)) _EventRow(item)],
    trailing: LinkButton(
      context.tr('View all'),
      () => _showHistory(context, items),
    ),
  );
}

void _showHistory(
  BuildContext context,
  List<Activity> items, {
  bool sessions = false,
}) {
  final loginEvents = items.where(
    (e) => e.event == ProfileEvent.login || e.event == ProfileEvent.logout,
  );
  final platform = switch (defaultTargetPlatform) {
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.windows => 'Windows',
    _ => 'RoomSense',
  };
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.tr(sessions ? 'Sessions' : 'Account activity')),
      scrollable: true,
      content: SizedBox(
        width: 470,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sessions) ...[
              Text(
                context.tr('This computer · {platform}', {
                  'platform': platform,
                }),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              for (final s
                  in AccessScope.of(context)?.access?.personalSessions ??
                      <LoginRecord>[])
                Text(
                  '#${s.number} · ${context.tr('Expires')} · ${context.display.timestamp(s.expires)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              const SizedBox(height: 12),
            ],
            for (final item in (sessions ? loginEvents : items).take(30)) ...[
              _EventRow(item),
              const Divider(),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Close')),
        ),
      ],
    ),
  );
}

class _EventRow extends StatelessWidget {
  const _EventRow(this.item);
  final Activity item;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color) = switch (item.event) {
      ProfileEvent.login => (LucideIcons.logIn, const Color(0xff10af84)),
      ProfileEvent.logout => (LucideIcons.logOut, theme.colorScheme.outline),
      ProfileEvent.updated => (
        LucideIcons.userRound,
        theme.colorScheme.primary,
      ),
      _ => (LucideIcons.shieldCheck, const Color(0xff9571ea)),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: color.withValues(alpha: .12),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(item.event.label),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  context.display.timestamp(item.at),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
