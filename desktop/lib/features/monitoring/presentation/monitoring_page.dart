import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_skeletons.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import 'monitoring_controller.dart';
import 'monitoring_scope.dart';
import 'widgets/comparison_card.dart';
import 'widgets/controls.dart';
import 'widgets/recent_readings.dart';

class MonitoringPage extends StatelessWidget {
  const MonitoringPage({super.key});
  static const title = 'Real-time monitoring';

  @override
  Widget build(BuildContext context) {
    final model = MonitoringScope.of(context);
    final theme = Theme.of(context);
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: ListenableBuilder(
          listenable: model,
          builder: (context, _) {
            final data = model.report;
            final snapshot = data?.snapshot;
            final feed = model.feed;
            final hasDevices =
                snapshot?.rooms.any((room) => room.devices.isNotEmpty) ?? false;
            const gap = SizedBox(height: 16);
            return SingleChildScrollView(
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
                      LiveHeader(model),
                      gap,
                      LoadingRegion(
                        loading: feed.initialLoading,
                        label: 'Connecting to sensors…',
                        placeholder: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 10,
                              children: [
                                FilterSkeleton(widths: [128, 138, 130, 165]),
                                SkeletonBar(width: 190, height: 36, radius: 9),
                              ],
                            ),
                            gap,
                            _Charts([
                              for (final _
                                  in model.metrics.isEmpty
                                      ? Metric.values
                                      : model.metrics)
                                const ChartSkeleton(
                                  height: 142,
                                  footer: TableSkeleton(compact: true),
                                ),
                            ]),
                            gap,
                            const TableSkeleton(),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (data == null)
                              _Message(
                                icon: LucideIcons.cloudOff,
                                title: context.tr('Couldn’t load readings'),
                                onRetry: model.refresh,
                              )
                            else ...[
                              if (data.cached ||
                                  feed.failed ||
                                  model.paused) ...[
                                _Notice(model),
                                gap,
                              ],
                              if ((data.cached || feed.failed) &&
                                  !context.prefs.get(Pref.showCached))
                                const SizedBox.shrink()
                              else if (!hasDevices)
                                _Message(
                                  icon: LucideIcons.radio,
                                  title: snapshot!.rooms.isEmpty
                                      ? context.tr('No rooms registered')
                                      : context.tr('No registered devices'),
                                  description: context.tr(
                                    'Monitoring starts when a room has a device with a supported sensor.',
                                  ),
                                )
                              else if (data.times.isEmpty)
                                _Message(
                                  icon: LucideIcons.radio,
                                  title: context.tr('No recorded measurements'),
                                )
                              else ...[
                                MonitoringFilters(model),
                                gap,
                                if (data.groups.isEmpty)
                                  _Message(
                                    icon: LucideIcons.unplug,
                                    title: context.tr(
                                      'No supported measurements',
                                    ),
                                    description: context.tr(
                                      'No sensor on this device matches your selection.',
                                    ),
                                    onRetry: model.resetFilters,
                                    action: context.tr('Reset filters'),
                                  )
                                else ...[
                                  _Charts([
                                    for (final entry in data.groups.entries)
                                      ComparisonCard(
                                        entry.value,
                                        key: ValueKey(entry.key),
                                      ),
                                  ]),
                                  gap,
                                  RecentReadings(data),
                                ],
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Charts extends StatelessWidget {
  const _Charts(this.cards);
  final List<Widget> cards;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final doubleColumn = bounds.maxWidth >= 790 * scale && cards.length > 1;
      final width = doubleColumn ? (bounds.maxWidth - 16) / 2 : bounds.maxWidth;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final card in cards)
            SizedBox(key: card.key, width: width, child: card),
        ],
      );
    },
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.model);
  final MonitoringController model;
  @override
  Widget build(BuildContext context) {
    final data = model.report!;
    final snapshot = data.snapshot;
    final failure = model.feed.failed;
    final reason = failure
        ? context.tr('Refresh failed')
        : snapshot.interruption != null
        ? context.tr(
            context.can(Permission.health)
                ? snapshot.interruption!
                : 'Measurement sync interrupted',
          )
        : context.tr('Readings outdated');
    final paused = model.paused && !failure && !data.cached;
    return Semantics(
      liveRegion: true,
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              paused ? LucideIcons.pause : LucideIcons.triangleAlert,
              size: 17,
              color: Condition.warning.ink(context),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                paused
                    ? context.tr(
                        'Display paused. Sensors continue collecting readings. Refresh to see the latest sample.',
                      )
                    : snapshot.timestamps.isEmpty
                    ? reason
                    : !context.prefs.get(Pref.showCached)
                    ? context.tr('{0}. Outdated readings hidden.', {
                        '0': reason,
                      })
                    : context.tr('{0}. Showing the last snapshot from {1}.', {
                        '0': reason,
                        '1': context.display.timestamp(snapshot.syncedAt),
                      }),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (!paused)
              TextButton(
                onPressed: model.feed.loading ? null : model.refresh,
                child: Text(context.tr('Retry')),
              ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.description,
    this.onRetry,
    this.action = 'Retry',
  });
  final IconData icon;
  final String title;
  final String? description;
  final VoidCallback? onRetry;
  final String action;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 52),
      child: Column(
        children: [
          Icon(icon, size: 32, color: theme.colorScheme.primary),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (description != null) ...[
            const SizedBox(height: 8),
            Text(
              description!,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(context.tr(action))),
        ],
      ),
    );
  }
}
