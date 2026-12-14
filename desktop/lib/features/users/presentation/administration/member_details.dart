part of '../users_page.dart';

class _Details extends StatelessWidget {
  const _Details(this.model, this.data, this.member);
  final _WorkspaceState model;
  final DirectoryReport data;
  final Member member;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final access = model.source;
    final info = member.info;
    final id = member.id;
    final own = id == access.user;
    final last =
        member.active &&
        member.role == AppRole.administrator &&
        data.assigned(AppRole.administrator).where((m) => m.active).length == 1;
    final events = data.events.where(
      (e) =>
          e.target == id ||
          e.action == AuditAction.configured && e.role == member.role,
    );
    final sessions = data.active(id);
    final activity = [
      ...member.profile.activity.where((e) => e.event != ProfileEvent.login),
      for (final s in data.sessions.where((s) => s.user == id))
        (event: ProfileEvent.login, at: s.created),
      ...member.profile.activity.where(
        (item) =>
            item.event == ProfileEvent.login &&
            !data.sessions.any((s) => s.user == id && s.created == item.at),
      ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    void role(AppRole next) => model.perform(
      'Change role?',
      context.tr('Change {0} from {1} to {2}? Access changes immediately.', {
        '0': info.fullName,
        '1': context.tr(member.role.label),
        '2': context.tr(next.label),
      }),
      'Change role',
      () => access.assignRole(id, next),
    );
    void toggle() => model.perform(
      member.active ? 'Deactivate account?' : 'Reactivate account?',
      context.tr(
        member.active
            ? 'End every session for {0} and prevent sign-in? Activity history will be kept.'
            : 'Allow {0} to sign in again with their assigned role?',
        {'0': info.fullName},
      ),
      member.active ? 'Deactivate' : 'Reactivate',
      () => access.setActive(id, !member.active),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => model.show(AccessTab.users),
            icon: const Icon(LucideIcons.arrowLeft, size: 16),
            label: Text(context.tr('All users')),
          ),
        ),
        const SizedBox(height: 8),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _bar([
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProfileAvatar(info, radius: 28, previewName: info.fullName),
                    const SizedBox(width: 14),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.fullName,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(info.email, style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _Status(member.active),
                    if (last)
                      Text(
                        context.tr(member.role.label),
                        style: theme.textTheme.titleSmall,
                      )
                    else
                      IgnorePointer(
                        ignoring: model.busy,
                        child: _rolePicker(context, member.role, role),
                      ),
                    if (!own)
                      OutlinedButton.icon(
                        onPressed: model.busy
                            ? null
                            : () => model.editor(member),
                        icon: const Icon(LucideIcons.pencil, size: 15),
                        label: Text(context.tr('Edit account')),
                      ),
                  ],
                ),
              ]),
              if (own) ...[
                gap,
                Text(
                  context.tr('Use My profile to edit your own details.'),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              if (last)
                Text(
                  context.tr('Keep at least one active administrator.'),
                  style: theme.textTheme.bodyMedium,
                ),
            ],
          ),
        ),
        gap,
        _split(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProfileCard('Account details', [
                ProfileRow(LucideIcons.userRound, 'Username', info.username),
                ProfileRow(LucideIcons.hash, 'Account ID', id),
                ProfileRow(
                  LucideIcons.calendarDays,
                  'Created',
                  context.display.timestamp(member.account.created),
                ),
                ProfileRow(
                  LucideIcons.clock3,
                  'Last login',
                  member.lastLogin == null
                      ? context.tr('Never')
                      : context.display.timestamp(member.lastLogin!),
                ),
              ]),
              gap,
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(context.tr('Effective permissions')),
                    gap,
                    if (member.active)
                      _Permissions(data.roles[member.role]!)
                    else
                      Text(
                        context.tr(
                          'No access while this account is deactivated.',
                        ),
                      ),
                  ],
                ),
              ),
              gap,
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(context.tr('Account actions')),
                    gap,
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (member.active)
                          OutlinedButton.icon(
                            icon: const Icon(LucideIcons.mail, size: 15),
                            onPressed: model.busy
                                ? null
                                : () => model.perform(
                                    'Request password recovery?',
                                    context.tr(
                                      'Start simulated recovery for {0}? Only the account owner should set a password.',
                                      {'0': info.email},
                                    ),
                                    'Request recovery',
                                    () => access.recover(id),
                                    success: 'Recovery requested. No email was sent in this simulation.',
                                  ),
                            label: Text(context.tr('Request recovery')),
                          ),
                        OutlinedButton.icon(
                          onPressed: model.busy || last ? null : toggle,
                          style: member.active
                              ? OutlinedButton.styleFrom(
                                  foregroundColor: theme.colorScheme.error,
                                )
                              : null,
                          icon: Icon(
                            member.active
                                ? LucideIcons.userMinus
                                : LucideIcons.userCheck,
                            size: 16,
                          ),
                          label: Text(
                            context.tr(
                              member.active
                                  ? 'Deactivate account'
                                  : 'Reactivate account',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _bar([
                      PanelTitle(context.tr('Active sessions')),
                      if (sessions.isNotEmpty)
                        TextButton(
                          onPressed: model.busy
                              ? null
                              : () => model.perform(
                                  'Revoke all sessions?',
                                  context.tr(
                                    'Sign {0} out on every simulated device?',
                                    {'0': info.fullName},
                                  ),
                                  'Revoke all',
                                  () => access.revoke(id),
                                ),
                          child: Text(context.tr('Revoke all')),
                        ),
                    ]),
                    if (sessions.isEmpty) _empty(context, 'No active sessions'),
                    for (final s in sessions)
                      _LoginRow(model, data, s, detail: true),
                  ],
                ),
              ),
              gap,
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(context.tr('Administrative changes')),
                    if (events.isEmpty)
                      _empty(context, 'No administrative changes'),
                    for (final e in events.take(6)) _EventRow(data, e),
                  ],
                ),
              ),
              gap,
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelTitle(context.tr('Recent activity')),
                    if (activity.isEmpty) _empty(context, 'No recent activity'),
                    for (final change in activity.take(8))
                      ProfileRow(
                        LucideIcons.clock3,
                        change.event.label,
                        context.display.timestamp(change.at),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
