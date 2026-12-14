import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/shared/presentation/strings.dart';

class DeviceInfo extends StatelessWidget {
  const DeviceInfo(
    this.device,
    this.observedAt, {
    super.key,
    this.owner,
    this.cached = false,
  });
  final Device device;
  final DateTime observedAt;
  final String? owner;
  final bool cached;
  @override
  Widget build(BuildContext context) {
    final status = device.linkAt(observedAt, unknown: cached);
    final theme = Theme.of(context);
    final supported = device.metrics
        .map((m) => context.tr(m.label))
        .join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(
              '${device.id} · ${context.tr(device.name)}',
              style: theme.textTheme.titleSmall,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Dot(
                  status == LinkState.inactive || status == LinkState.unknown
                      ? Condition.unknown
                      : status == LinkState.online
                      ? Condition.healthy
                      : Condition.warning,
                  size: 7,
                ),
                const SizedBox(width: 5),
                Text(
                  context.tr(status.label),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (owner != null)
          Text(
            owner!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        Text(
          supported.isEmpty ? context.tr('No sensor channels') : supported,
          style: theme.textTheme.bodySmall,
        ),
        Text(
          context.tr('Last contact · {0}', {
            '0': context.display.timestamp(device.lastSeen),
          }),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
