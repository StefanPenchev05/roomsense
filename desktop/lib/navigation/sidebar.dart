import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/session.dart';
import 'section.dart';

class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.compact,
    required this.current,
    required this.onSelect,
    required this.onSearch,
  });

  static const width = 242.0;
  final bool compact;
  final Section current;
  final ValueChanged<Section> onSelect;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final padding = compact ? 12.0 : 16.0;
    final short = MediaQuery.heightOf(context) < 750;
    final tight = MediaQuery.heightOf(context) < 670;

    return Material(
      color: colors.surfaceContainerLow,
      child: Container(
        width: compact ? 72 : width,
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: colors.outlineVariant)),
        ),
        child: Column(
          children: [
            SizedBox(
              height: tight ? 60 : 74,
              child: Row(
                mainAxisAlignment: compact
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  if (!compact) const SizedBox(width: 22),
                  Image.asset(
                    'assets/images/mark.png',
                    height: 36,
                    width: 36,
                    excludeFromSemantics: true,
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 9),
                    Flexible(
                      child: FittedBox(
                        child: Text(
                          'RoomSense',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  padding,
                  4,
                  padding,
                  short ? 6 : 16,
                ),
                children: [
                  if (compact)
                    IconButton(
                      onPressed: onSearch,
                      icon: const Icon(LucideIcons.search),
                      tooltip: 'Search sections',
                    )
                  else
                    _SearchButton(onTap: onSearch),
                  for (final group in SectionGroup.values) ...[
                    if (compact)
                      Divider(height: short ? 14 : 22, indent: 8, endIndent: 8)
                    else
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          13,
                          short ? 13 : 28,
                          0,
                          short ? 5 : 9,
                        ),
                        child: Text(
                          group.label.toUpperCase(),
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    for (final section in Section.values.where(
                      (page) => page.group == group,
                    ))
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: tight ? .5 : 1.5,
                        ),
                        child: _SectionButton(
                          section: section,
                          selected: current == section,
                          compact: compact,
                          tight: tight,
                          onTap: () => onSelect(section),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: padding - 4,
                vertical: short ? 6 : 13,
              ),
              child: _ProfileMenu(compact: compact, onSelect: onSelect),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionButton extends StatelessWidget {
  const _SectionButton({
    required this.section,
    required this.selected,
    required this.compact,
    required this.tight,
    required this.onTap,
  });

  final Section section;
  final bool selected;
  final bool compact;
  final bool tight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    final button = Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          hoverColor: colors.onSurface.withValues(alpha: 0.045),
          child: Container(
            constraints: BoxConstraints(minHeight: tight ? 35 : 41),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 0 : 13,
              vertical: 6,
            ),
            child: Row(
              mainAxisAlignment: compact
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(section.icon, size: 18.5, color: color),
                if (!compact) ...[
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      section.label,
                      style:
                          (selected
                                  ? theme.textTheme.titleSmall
                                  : theme.textTheme.bodyMedium)
                              ?.copyWith(color: color),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return compact ? Tooltip(message: section.label, child: button) : button;
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final mac = theme.platform == TargetPlatform.macOS;
    return Semantics(
      button: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              children: [
                Icon(LucideIcons.search, size: 16, color: colors.outline),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Search',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 13.5),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      mac ? '⌘ K' : 'Ctrl K',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({required this.compact, required this.onSelect});
  final bool compact;
  final ValueChanged<Section> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = Session.of(context).user;
    return PopupMenuButton<Section>(
      tooltip: 'Account menu',
      borderRadius: BorderRadius.circular(10),
      onSelected: onSelect,
      itemBuilder: (_) => [
        for (final page in [Section.users, Section.settings])
          PopupMenuItem(
            value: page,
            child: Row(
              children: [
                Icon(page.icon, size: 17),
                const SizedBox(width: 12),
                Text(page.label, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 9),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: colors.primaryContainer,
              child: Text(
                user.initials,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colors.primary,
                  fontSize: 13,
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.role,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronsUpDown, color: colors.outline, size: 16),
            ],
          ],
        ),
      ),
    );
  }
}
