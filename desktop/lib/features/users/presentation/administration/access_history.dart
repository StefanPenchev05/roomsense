part of '../users_page.dart';

class _Sessions extends StatefulWidget {
  const _Sessions(this.model, this.data);
  final _WorkspaceState model;
  final DirectoryReport data;
  @override
  State<_Sessions> createState() => _SessionsState();
}

class _SessionsState extends State<_Sessions> {
  LoginState? filter = LoginState.active;
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final entries = data.sessions.where(
      (s) => filter == null || s.state(data.time) == filter,
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bar([
            Text(
              context.tr('Active sessions · {0}', {'0': data.active().length}),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ChoiceButton<LoginState>(
              label: context.tr(filter?.label ?? 'All statuses'),
              hint: context.tr('Session status'),
              icon: LucideIcons.monitor,
              choices: {
                for (final s in LoginState.values) s: context.tr(s.label),
              },
              selected: filter,
              all: context.tr('All statuses'),
              onSelect: (s) => setState(() => filter = s),
            ),
          ]),
          gap,
          if (entries.isEmpty) _empty(context, 'No matching sessions'),
          for (final s in entries) ...[
            const Divider(),
            _LoginRow(widget.model, data, s),
          ],
        ],
      ),
    );
  }
}

class _LoginRow extends StatelessWidget {
  const _LoginRow(this.model, this.data, this.record, {this.detail = false});
  final _WorkspaceState model;
  final DirectoryReport data;
  final LoginRecord record;
  final bool detail;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = data.members[record.user]!;
    final current = record.number == model.source.number;
    final state = record.state(data.time);
    Widget time(String label, DateTime date) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.tr(label), style: theme.textTheme.bodySmall),
        Text(
          context.display.timestamp(date),
          style: theme.textTheme.titleSmall,
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: _bar([
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!detail)
              TextButton.icon(
                onPressed: () => model.inspect(m),
                icon: ProfileAvatar(
                  m.info,
                  previewName: m.info.fullName,
                  radius: 16,
                ),
                label: Text(m.info.fullName),
              ),
            Text(
              '${context.tr(current ? 'This computer' : 'Other desktop')} · #${record.number} · ${context.tr(state.label)}',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
        Wrap(
          spacing: 24,
          runSpacing: 10,
          children: [
            time('Created', record.created),
            time('Last activity', record.last),
            time('Expires', record.expires),
          ],
        ),
        if (state == LoginState.active)
          OutlinedButton.icon(
            onPressed: model.busy
                ? null
                : () => model.perform(
                    'Revoke session?',
                    context.tr(
                      'End session #{0} for {1}? They will need to sign in again.',
                      {'0': record.number, '1': m.info.fullName},
                    ),
                    'Revoke',
                    () => model.source.revoke(m.id, session: record.number),
                  ),
            icon: const Icon(LucideIcons.logOut, size: 15),
            label: Text(context.tr('Revoke')),
          ),
      ]),
    );
  }
}

class _Audit extends StatefulWidget {
  const _Audit(this.model, this.data);
  final _WorkspaceState model;
  final DirectoryReport data;
  @override
  State<_Audit> createState() => _AuditState();
}

class _AuditState extends State<_Audit> {
  String query = '';
  AuditAction? action;
  bool newest = true;
  @override
  Widget build(BuildContext context) {
    final rows = selectActivity(
      widget.data,
      query: query,
      action: action,
      newest: newest,
      tr: context.tr,
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bar([
            _Search('Search activity', query, (v) => setState(() => query = v)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceButton<AuditAction>(
                  label: context.tr(action?.label ?? 'All actions'),
                  hint: context.tr('Filter actions'),
                  icon: LucideIcons.listFilter,
                  choices: {
                    for (final a in AuditAction.values) a: context.tr(a.label),
                  },
                  selected: action,
                  all: context.tr('All actions'),
                  onSelect: (v) => setState(() => action = v),
                ),
                OutlinedButton.icon(
                  onPressed: () => setState(() => newest = !newest),
                  icon: const Icon(LucideIcons.arrowUpDown, size: 16),
                  label: Text(
                    context.tr(newest ? 'Newest first' : 'Oldest first'),
                  ),
                ),
              ],
            ),
          ]),
          gap,
          if (rows.isEmpty)
            _empty(
              context,
              widget.data.events.isEmpty
                  ? 'No administrative changes'
                  : 'No matching events',
            ),
          for (final e in rows) ...[
            const Divider(),
            _EventRow(
              widget.data,
              e,
              onTap: e.target == null
                  ? null
                  : () => widget.model.inspect(widget.data.members[e.target]!),
            ),
          ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow(this.data, this.event, {this.onTap});
  final DirectoryReport data;
  final AccessEvent event;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = event;
    final label = [
      context.tr(e.action.label),
      if (e.target != null) data.members[e.target]!.info.fullName,
      if (e.sessionNumber != null) '#${e.sessionNumber}',
      if (e.role != null)
        [
          if (e.before != null) context.tr(e.before!.label),
          context.tr(e.role!.label),
        ].join(' → '),
    ].join(' · ');
    final actor = data.members[e.actor]!.info.fullName;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(
              LucideIcons.history,
              size: 17,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    context.tr('By {0} · {1}', {
                      '0': actor,
                      '1': context.display.timestamp(e.at),
                    }),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (e.action == AuditAction.configured)
                    Text(
                      context.tr('Optional permissions · {0}', {
                        '0': e.permissions.difference(AppRole.core).isEmpty
                            ? context.tr('None')
                            : e.permissions
                                  .where((p) => !AppRole.core.contains(p))
                                  .map((p) => context.tr(p.label))
                                  .join(', '),
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            if (onTap != null) const Icon(LucideIcons.chevronRight, size: 16),
          ],
        ),
      ),
    );
  }
}
