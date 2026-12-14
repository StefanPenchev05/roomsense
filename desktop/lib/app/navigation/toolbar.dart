import 'package:roomsense/shared/presentation/strings.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/presentation/widgets/security_cards.dart'
    show SignOutButton;

import 'package:roomsense/features/alerts/presentation/alert_scope.dart';

import 'section.dart';

class WorkspaceToolbar extends StatelessWidget {
  const WorkspaceToolbar({
    super.key,
    required this.current,
    required this.collapsed,
    required this.onMenu,
    required this.onToggleTheme,
    required this.onAlerts,
    required this.simulation,
    required this.onScenarioChanged,
    this.onSearch,
  });

  final Section? current;
  final Scenario? simulation;
  final ValueChanged<Scenario> onScenarioChanged;
  final bool collapsed;
  final VoidCallback onMenu;
  final VoidCallback onAlerts;
  final VoidCallback onToggleTheme;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unread = AlertScope.of(context).model.unread;
    final dark = theme.brightness == Brightness.dark;
    final sidebarLabel = context.tr(
      collapsed ? 'Open sidebar' : 'Collapse sidebar',
    );
    final themeLabel = context.tr(
      dark ? 'Switch to light mode' : 'Switch to dark mode',
    );
    final narrow = onSearch != null;
    final width = MediaQuery.sizeOf(context).width;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final wide = width >= 810 * scale;
    final compact = narrow || width < 600 * scale;
    final showSignOutLabel = width >= 1150 * scale;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 6 : 22),
      height: 66,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: sidebarLabel,
            onPressed: onMenu,
            icon: Icon(
              narrow ? LucideIcons.menu : LucideIcons.panelLeft,
              semanticLabel: sidebarLabel,
            ),
          ),
          if (wide) ...[
            const VerticalDivider(width: 30, indent: 23, endIndent: 23),
            Text(
              context.tr(current?.group.label ?? 'Account'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.outline,
                fontSize: 13.5,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Icon(
                LucideIcons.chevronRight,
                color: colors.outline,
                size: 14,
              ),
            ),
          ] else
            const SizedBox(width: 6),
          Expanded(
            child: Text(
              context.tr(current?.label ?? 'My profile'),
              style: theme.textTheme.titleSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onSearch != null)
            IconButton(
              tooltip: context.tr('Search sections'),
              onPressed: onSearch,
              icon: Icon(
                LucideIcons.search,
                semanticLabel: context.tr('Search sections'),
              ),
            ),
          if (simulation case final selected?) ...[
            PopupMenuButton<Scenario>(
              tooltip: context.tr('Simulation scenarios'),
              initialValue: selected,
              borderRadius: BorderRadius.circular(9),
              onSelected: onScenarioChanged,
              itemBuilder: (context) => [
                for (final scenario in Scenario.values)
                  PopupMenuItem(
                    height: 40,
                    value: scenario,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 26,
                          child: scenario == selected
                              ? Icon(
                                  LucideIcons.check,
                                  size: 16,
                                  color: colors.primary,
                                )
                              : null,
                        ),
                        Flexible(
                          child: Text(
                            context.tr(scenario.label),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: compact
                    ? Icon(LucideIcons.radio, size: 18, color: colors.primary)
                    : Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: colors.primary.withValues(alpha: .13),
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 11),
                          Text(
                            selected == Scenario.live
                                ? context.tr('Simulation mode')
                                : context.tr(selected.label),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            LucideIcons.chevronDown,
                            size: 14,
                            color: colors.outline,
                          ),
                        ],
                      ),
              ),
            ),
            if (!narrow)
              const VerticalDivider(width: 24, indent: 23, endIndent: 23),
          ],
          IconButton(
            tooltip: themeLabel,
            onPressed: onToggleTheme,
            icon: Icon(
              dark ? LucideIcons.sun : LucideIcons.moon,
              semanticLabel: themeLabel,
            ),
          ),
          IconButton(
            tooltip: context.tr('Open alerts'),
            onPressed: onAlerts,
            icon: Badge.count(
              count: unread,
              isLabelVisible: unread > 0,
              child: Icon(
                LucideIcons.bell,
                semanticLabel: context.tr('{0} unread notifications', {
                  '0': unread,
                }),
              ),
            ),
          ),
          // My profile already has this action in its page header.
          if (current != null) ...[
            if (showSignOutLabel)
              const VerticalDivider(width: 24, indent: 23, endIndent: 23),
            SignOutButton(compact: !showSignOutLabel),
          ],
        ],
      ),
    );
  }
}
