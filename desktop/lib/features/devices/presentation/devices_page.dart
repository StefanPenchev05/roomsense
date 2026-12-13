import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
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
        final empty =
            data != null &&
            data.unassigned.isEmpty &&
            data.rooms.every((room) => room.devices.isEmpty);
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
              : null,
        );
      },
    );
  }
}
