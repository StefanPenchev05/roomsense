import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_detail.dart';
import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/system_health/presentation/health_controller.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

class DevicesPage extends StatelessWidget {
  const DevicesPage({super.key});

  static const title = 'IoT device management';

  @override
  Widget build(BuildContext context) {
    final source = OverviewScope.of(context);
    final feed = source.controller.feed;
    return ListenableBuilder(
      listenable: feed,
      builder: (context, _) {
        final data = feed.snapshot;
        final empty = data?.inventory.isEmpty ?? false;
        return SectionPlaceholder(
          title: title,
          description: empty ? 'No registered devices' : 'Register sensor nodes, assign them to rooms, and check their connections.',
          detail: feed.initialLoading
              ? const Skeleton(
                  'Loading devices…',
                  child: Column(
                    children: [
                      SkeletonBar(width: 338, height: 14),
                      SizedBox(height: 10),
                      SkeletonBar(width: 224, height: 14),
                    ],
                  ),
                )
              : feed.failed && data == null
              ? Column(
                  children: [
                    Text(context.tr('Couldn’t load devices.')),
                    TextButton(
                      onPressed: source.refresh,
                      child: Text(context.tr('Retry')),
                    ),
                  ],
                )
              : empty || data == null
              ? null
              : Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (context.can(Permission.health))
                      TextButton(
                        onPressed: () {
                          HealthScope.of(context).inspect(Component.fleet);
                          source.open(OverviewDestination.health);
                        },
                        child: Text(context.tr('Device health')),
                      ),
                    ChoiceButton<String>(
                      label: context.tr('Device details'),
                      hint: context.tr('Device details'),
                      icon: LucideIcons.cpu,
                      choices: {
                        for (final d in data.inventory)
                          d.id: '${d.id} · ${context.tr(d.name)}',
                      },
                      onSelect: (id) =>
                          showDevice(context, AlertScope.of(context), id!),
                    ),
                    OutlinedButton(
                      onPressed: () => AlertScope.of(context).open(
                        const AlertRequest(category: AlertCategory.device),
                      ),
                      child: Text(context.tr('Device alerts')),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
