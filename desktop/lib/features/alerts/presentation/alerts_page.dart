import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'alert_controller.dart';
import 'alert_scope.dart';
import 'alert_widgets.dart';
import 'alert_list.dart';
import 'notification_centre.dart';
import 'rule_list.dart';

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key});
  static const title = 'Alerts and notifications';

  @override
  Widget build(BuildContext context) {
    final scope = AlertScope.of(context);
    return _Workspace(key: ObjectKey(scope.request), scope: scope);
  }
}

class _Workspace extends StatefulWidget {
  const _Workspace({super.key, required this.scope});
  final AlertScope scope;
  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<_Workspace> {
  late AlertTab tab = widget.scope.request.tab;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scope = widget.scope;
    final model = scope.model;
    final feed = model.feed;
    final book = model.book;
    final counts = [
      model.records.where((r) => r.active).length,
      model.records.where((r) => !r.active).length,
      book.rules.length,
      model.unread,
    ];
    final issue = feed.failed
        ? feed.timedOut
              ? 'Connection timed out'
              : 'Data sync failed'
        : model.technical
        ? feed.snapshot?.interruption
        : feed.snapshot?.online == false
        ? 'Measurement sync interrupted'
        : null;
    Widget notice(String message, [VoidCallback? retry]) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              LucideIcons.triangleAlert,
              size: 18,
              color: Severity.warning.ink(context),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(context.tr(message)),
              ),
            ),
            if (retry != null)
              TextButton(onPressed: retry, child: Text(context.tr('Retry'))),
          ],
        ),
      ),
    );
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? colors.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.widthOf(context) > 1050 ? 28 : 16,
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
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 8,
                    spacing: 10,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr(AlertsPage.title),
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          IconButton.outlined(
                            tooltip: context.tr(
                              feed.loading
                                  ? 'Syncing measurements…'
                                  : 'Refresh readings',
                            ),
                            onPressed: feed.loading ? null : scope.refresh,
                            icon: feed.loading && !model.pending
                                ? MediaQuery.disableAnimationsOf(context) ||
                                          MediaQuery.highContrastOf(context)
                                      ? const Icon(LucideIcons.clock3, size: 16)
                                      : const SizedBox.square(
                                          dimension: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                : const Icon(LucideIcons.refreshCw, size: 16),
                          ),
                          OutlinedButton.icon(
                            onPressed: scope.preferences,
                            icon: const Icon(LucideIcons.settings2, size: 16),
                            label: Text(context.tr('Notification settings')),
                          ),
                        ],
                      ),
                    ],
                  ),
                  space,
                  Panel(
                    padding: const EdgeInsets.all(6),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final t in AlertTab.values)
                          if (t != AlertTab.rules || model.canManageRules)
                            Semantics(
                              selected: t == tab,
                              label: model.pending
                                  ? null
                                  : switch (t) {
                                      AlertTab.inbox => context.tr(
                                        '{0} unread notifications',
                                        {'0': model.unread},
                                      ),
                                      AlertTab.history => context.tr(
                                        '{0} resolved alerts',
                                        {'0': counts[t.index]},
                                      ),
                                      _ => null,
                                    },
                              child: TextButton.icon(
                                key: ValueKey(t),
                                style: TextButton.styleFrom(
                                  backgroundColor: t == tab
                                      ? colors.primaryContainer
                                      : Colors.transparent,
                                  foregroundColor: t == tab
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: () => setState(() => tab = t),
                                icon: Icon(
                                  const [
                                    LucideIcons.activity,
                                    LucideIcons.history,
                                    LucideIcons.slidersHorizontal,
                                    LucideIcons.bell,
                                  ][t.index],
                                  size: 16,
                                ),
                                label: Text(
                                  context.tr(t.label) +
                                      (model.pending
                                          ? ''
                                          : '   ${counts[t.index]}'),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  space,
                  if (model.recovered)
                    notice('Invalid alert data was replaced with defaults.'),
                  if (model.unavailable || model.unsaved)
                    notice(
                      model.unavailable
                          ? 'Saved alerts unavailable. Showing this session only.'
                          : 'Alert changes haven’t been saved.',
                      model.retry,
                    ),
                  if (issue != null)
                    notice(issue, feed.loading ? null : scope.refresh),
                  LoadingRegion(
                    loading: model.pending,
                    label: 'Loading alerts…',
                    placeholder: Column(
                      children: [
                        if (tab == AlertTab.active) ...[
                          SummaryGrid(
                            List.filled(
                              4,
                              const Panel(child: SkeletonRows(count: 1)),
                            ),
                          ),
                          space,
                        ],
                        const Panel(
                          child: SkeletonRows(
                            count: 6,
                            icons: true,
                            rowHeight: 72,
                          ),
                        ),
                      ],
                    ),
                    child: switch (tab) {
                      AlertTab.active || AlertTab.history => AlertList(
                        key: ValueKey(tab.name),
                        request: tab == scope.request.tab
                            ? scope.request
                            : AlertRequest(tab: tab),
                      ),
                      AlertTab.rules =>
                        model.canManageRules
                            ? const RuleList()
                            : const AccessDenied(),
                      AlertTab.inbox => const NotificationCentre(),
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
