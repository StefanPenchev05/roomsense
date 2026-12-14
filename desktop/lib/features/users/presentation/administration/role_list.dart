part of '../users_page.dart';

class _Roles extends StatelessWidget {
  const _Roles(this.model, this.data);
  final _WorkspaceState model;
  final DirectoryReport data;

  Future<void> edit(BuildContext context, AppRole role) async {
    final draft = {...data.roles[role]!};
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          return AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.all(14),
            title: Text(context.tr(role.label)),
            content: SizedBox(
              width: 450,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr(
                      'These permissions apply to everyone with this role. Basic viewing and personal preferences stay available.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final p in role.configurable)
                    CheckboxListTile(
                      key: ValueKey(p),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        context.tr(p.label),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      value: draft.contains(p),
                      onChanged: (v) => update(() {
                        if (v == true) {
                          draft.add(p);
                          if (p == Permission.thresholds ||
                              p == Permission.assign) {
                            draft.add(Permission.edit);
                          }
                        } else {
                          draft.remove(p);
                          if (p == Permission.edit) {
                            draft.removeAll({
                              Permission.assign,
                              Permission.thresholds,
                            });
                          }
                        }
                      }),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.tr('Cancel')),
              ),
              FilledButton(
                onPressed:
                    draft.length == data.roles[role]!.length &&
                        draft.containsAll(data.roles[role]!)
                    ? null
                    : () => Navigator.pop(context, true),
                child: Text(context.tr('Review changes')),
              ),
            ],
          );
        },
      ),
    );
    if (result != true || !context.mounted) return;
    final before = data.roles[role]!;
    String list(Set<Permission> rights) =>
        rights.map((p) => context.tr(p.label)).join(', ');
    await model.perform(
      'Change role permissions?',
      [
        context.tr('Apply changes to all accounts with the {0} role?', {
          '0': context.tr(role.label),
        }),
        if (draft.difference(before).isNotEmpty)
          context.tr('Allow · {0}', {'0': list(draft.difference(before))}),
        if (before.difference(draft).isNotEmpty)
          context.tr('Remove · {0}', {'0': list(before.difference(draft))}),
      ].join('\n\n'),
      'Apply changes',
      () => model.source.configureRole(role, draft),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in AppRole.values) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _bar([
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        r == AppRole.administrator
                            ? LucideIcons.shieldCheck
                            : r == AppRole.operator
                            ? LucideIcons.slidersHorizontal
                            : LucideIcons.eye,
                        color: theme.colorScheme.primary,
                        size: 19,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          context.tr(r.label),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    runSpacing: 6,
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton.icon(
                        icon: const Icon(LucideIcons.users, size: 16),
                        onPressed: () {
                          model.update(() {
                            model.role = r;
                            model.active = null;
                            model.query = '';
                          });
                          model.show(AccessTab.users);
                        },
                        label: Text(
                          context.tr('Users · {0}', {
                            '0': data.assigned(r).length,
                          }),
                        ),
                      ),
                      if (r == AppRole.administrator)
                        Text(
                          context.tr('Protected role'),
                          style: theme.textTheme.titleSmall,
                        )
                      else
                        OutlinedButton.icon(
                          icon: const Icon(LucideIcons.pencil, size: 15),
                          onPressed: model.busy ? null : () => edit(context, r),
                          label: Text(context.tr('Edit permissions')),
                        ),
                    ],
                  ),
                ]),
                const SizedBox(height: 6),
                Text(
                  context.tr(r.description),
                  style: theme.textTheme.bodyMedium,
                ),
                gap,
                _Permissions(data.roles[r]!),
              ],
            ),
          ),
          gap,
        ],
      ],
    );
  }
}

class _Permissions extends StatelessWidget {
  const _Permissions(this.rights);
  final Set<Permission> rights;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, b) {
        final width = b.maxWidth / MediaQuery.textScalerOf(context).scale(1);
        final columns = width >= 930
            ? 3
            : width >= 600
            ? 2
            : 1;
        return Wrap(
          runSpacing: 10,
          spacing: 12,
          children: [
            for (final p in Permission.values)
              if (rights.contains(p))
                SizedBox(
                  width: (b.maxWidth - 12 * (columns - 1)) / columns,
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.check,
                        size: 15,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(p.label),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}
