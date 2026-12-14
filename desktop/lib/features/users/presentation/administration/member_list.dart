part of '../users_page.dart';

class _MemberList extends StatelessWidget {
  const _MemberList(this.model, this.data);
  final _WorkspaceState model;
  final DirectoryReport data;

  @override
  Widget build(BuildContext context) {
    final all = data.members.values;
    final active = all.where((m) => m.active).length;
    final rows = selectMembers(
      data,
      query: model.query,
      role: model.role,
      active: model.active,
      order: model.order,
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final filtered =
        model.active != null || model.role != null || model.query.isNotEmpty;
    void filter({AppRole? role, bool? active}) => model.update(() {
      model.active = active;
      model.role = role;
      model.query = '';
    });
    final stats = [
      (
        'Registered users',
        all.length,
        LucideIcons.users,
        colors.primary,
        () => filter(),
      ),
      (
        'Active accounts',
        active,
        LucideIcons.userCheck,
        Condition.healthy.ink(context),
        () => filter(active: true),
      ),
      (
        'Deactivated',
        all.length - active,
        LucideIcons.userMinus,
        colors.onSurfaceVariant,
        () => filter(active: false),
      ),
      (
        'Administrators',
        data.assigned(AppRole.administrator).length,
        LucideIcons.shieldCheck,
        Metric.co2.color,
        () => filter(role: AppRole.administrator),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, b) {
            final w = b.maxWidth / MediaQuery.textScalerOf(context).scale(1);
            final columns = w >= 840
                ? 4
                : w >= 330
                ? 2
                : 1;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (label, n, icon, color, action) in stats)
                  SizedBox(
                    width: (b.maxWidth - (columns - 1) * 12) / columns,
                    child: Panel(
                      onTap: action,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(icon, color: color, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.tr(label),
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text('$n', style: theme.textTheme.headlineSmall),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _bar([
                _Search(
                  'Search users',
                  model.query,
                  (v) => model.update(() => model.query = v),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceButton<AppRole>(
                      label: context.tr(model.role?.label ?? 'All roles'),
                      hint: context.tr('Role'),
                      icon: LucideIcons.shield,
                      all: context.tr('All roles'),
                      selected: model.role,
                      choices: {
                        for (final role in AppRole.values)
                          role: context.tr(role.label),
                      },
                      onSelect: (v) => model.update(() => model.role = v),
                    ),
                    ChoiceButton<bool>(
                      label: context.tr(
                        model.active == null
                            ? 'All statuses'
                            : model.active!
                            ? 'Active'
                            : 'Deactivated',
                      ),
                      hint: context.tr('Status'),
                      icon: LucideIcons.circleCheck,
                      all: context.tr('All statuses'),
                      selected: model.active,
                      choices: {
                        true: context.tr('Active'),
                        false: context.tr('Deactivated'),
                      },
                      onSelect: (v) => model.update(() => model.active = v),
                    ),
                    ChoiceButton<UserOrder>(
                      label: context.tr(model.order.label),
                      hint: context.tr('Sort users'),
                      icon: LucideIcons.arrowUpDown,
                      selected: model.order,
                      choices: {
                        for (final order in UserOrder.values)
                          order: context.tr(order.label),
                      },
                      onSelect: (v) => model.update(() => model.order = v!),
                    ),
                    if (filtered)
                      TextButton(
                        onPressed: filter,
                        child: Text(context.tr('Clear filters')),
                      ),
                  ],
                ),
              ]),
              gap,
              LayoutBuilder(
                builder: (context, b) {
                  final wide =
                      b.maxWidth >=
                      865 * MediaQuery.textScalerOf(context).scale(1);
                  Widget cell(Widget child, int flex) => Expanded(
                    flex: flex,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: child,
                    ),
                  );
                  Widget label(String text) => Text(
                    context.tr(text),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  );
                  Widget row(Member m) {
                    final name = Row(
                      children: [
                        ProfileAvatar(
                          m.info,
                          previewName: m.info.fullName,
                          radius: 19,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.info.fullName,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                m.info.email,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                    Widget timestamp(DateTime? time) {
                      if (time == null) {
                        return Text(
                          context.tr('Never'),
                          style: theme.textTheme.bodyMedium,
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.display.date(time),
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.display.clock(time, seconds: true),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      );
                    }

                    final created = context.display.timestamp(
                      m.account.created,
                    );
                    final last = m.lastLogin == null
                        ? context.tr('Never')
                        : context.display.timestamp(m.lastLogin!);
                    final role = Text(
                      context.tr(m.role.label),
                      style: theme.textTheme.bodyMedium,
                    );
                    final status = _Status(m.active);
                    const chevron = Icon(LucideIcons.chevronRight, size: 16);
                    return InkWell(
                      key: ValueKey('member-${m.id}'),
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => model.inspect(m),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 6,
                        ),
                        child: wide
                            ? Row(
                                children: [
                                  cell(name, 34),
                                  cell(role, 15),
                                  cell(status, 15),
                                  cell(timestamp(m.account.created), 18),
                                  cell(timestamp(m.lastLogin), 18),
                                  chevron,
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: name),
                                      chevron,
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 14,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [role, status],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${context.tr('Created')} · $created',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  Text(
                                    '${context.tr('Last login')} · $last',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                      ),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              cell(label('User'), 34),
                              cell(label('Role'), 15),
                              cell(label('Status'), 15),
                              cell(label('Created'), 18),
                              cell(label('Last login'), 18),
                              const SizedBox(width: 16),
                            ],
                          ),
                        ),
                      if (rows.isEmpty)
                        _empty(
                          context,
                          all.isEmpty
                              ? 'No registered users'
                              : 'No matching users',
                        ),
                      for (final m in rows) ...[
                        const Divider(height: 1),
                        row(m),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        gap,
        if (!filtered)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelTitle(context.tr('Recently registered')),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    for (final m in selectMembers(data).take(4))
                      TextButton.icon(
                        onPressed: () => model.inspect(m),
                        icon: ProfileAvatar(
                          m.info,
                          previewName: m.info.fullName,
                          radius: 15,
                        ),
                        label: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.info.fullName),
                            Text(
                              context.display.timestamp(m.account.created),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.active);
  final bool active;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = active
        ? Condition.healthy.ink(context)
        : theme.colorScheme.onSurfaceVariant;
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? LucideIcons.circleCheck : LucideIcons.circleMinus,
              size: 14,
              color: color,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                context.tr(active ? 'Active' : 'Inactive'),
                style: theme.textTheme.labelMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
