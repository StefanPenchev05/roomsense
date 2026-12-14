import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'health_controller.dart';

const gap = SizedBox(height: 16);
const inset = EdgeInsets.symmetric(vertical: 15, horizontal: 18);

extension StatusStyle on ServiceState {
  Condition get condition => switch (this) {
    ServiceState.operational => Condition.healthy,
    ServiceState.degraded => Condition.warning,
    ServiceState.unavailable => Condition.critical,
    ServiceState.unknown => Condition.unknown,
  };
  IconData get icon => switch (this) {
    ServiceState.operational => LucideIcons.circleCheck,
    ServiceState.degraded => LucideIcons.triangleAlert,
    ServiceState.unavailable => LucideIcons.circleX,
    ServiceState.unknown => LucideIcons.circleHelp,
  };
}

extension ServiceIcon on Component {
  IconData get icon => switch (this) {
    Component.server => LucideIcons.server,
    Component.backend => LucideIcons.box,
    Component.api => LucideIcons.braces,
    Component.gateway => LucideIcons.arrowRightLeft,
    Component.broker => LucideIcons.radio,
    Component.worker => LucideIcons.workflow,
    Component.database => LucideIcons.database,
    Component.tunnel => LucideIcons.cloud,
    Component.fleet => LucideIcons.cpu,
  };
}

extension MeasurementStyle on Indicator {
  Color color(BuildContext context) => switch (this) {
    Indicator.memory => Metric.humidity.color,
    Indicator.storage => Metric.co2.color,
    Indicator.temperature => Metric.noise.color,
    _ => Theme.of(context).colorScheme.primary,
  };
  IconData get icon => switch (this) {
    Indicator.cpu => LucideIcons.cpu,
    Indicator.memory => LucideIcons.memoryStick,
    Indicator.storage => LucideIcons.hardDrive,
    Indicator.temperature => LucideIcons.thermometer,
    _ => component.icon,
  };
  String format(
    BuildContext context,
    double? value, {
    bool difference = false,
  }) {
    if (value == null) return '—';
    if (this == Indicator.temperature) {
      return context.display.format(
        Metric.temperature,
        value,
        difference: difference,
      );
    }
    final v = number(
      context,
      value,
      unit == '%' || this == Indicator.query ? 1 : 0,
    );
    return unit == '%' ? '$v%' : '$v $unit';
  }
}

String number(BuildContext context, num v, [int digits = 1]) {
  final n = v.toStringAsFixed(digits);
  return context.display.french ? n.replaceAll('.', ',') : n;
}

String stamp(BuildContext context, DateTime? time) =>
    time == null ? context.tr('Unknown') : context.display.timestamp(time);

class HealthBadge extends StatelessWidget {
  const HealthBadge(this.state, {super.key});
  final ServiceState state;
  @override
  Widget build(BuildContext context) {
    final ink = state.condition.ink(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(state.icon, color: ink, size: 15),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              context.tr(state.label),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

class HealthGrid extends StatelessWidget {
  const HealthGrid(
    this.children, {
    super.key,
    this.columns = 4,
    this.minimum = 195,
    this.spacing = 12,
  });
  final List<Widget> children;
  final int columns;
  final double minimum, spacing;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, b) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final count = ((b.maxWidth + spacing) / (minimum * scale + spacing))
          .floor()
          .clamp(1, columns);
      final cols = count == 3 && columns == 4 ? 2 : count;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final child in children)
            SizedBox(
              width: (b.maxWidth - (cols - 1) * spacing) / cols,
              child: child,
            ),
        ],
      );
    },
  );
}

class SplitPanels extends StatelessWidget {
  const SplitPanels(this.first, this.second, {super.key, this.ratio = 6});
  final Widget first, second;
  final int ratio;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, b) =>
        b.maxWidth >= 910 * MediaQuery.textScalerOf(context).scale(1)
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: ratio, child: first),
              const SizedBox(width: 16),
              Expanded(flex: 10 - ratio, child: second),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, gap, second],
          ),
  );
}

class HealthRow extends StatelessWidget {
  const HealthRow(
    this.icon,
    this.title, {
    super.key,
    this.subtitle,
    this.trailing,
    this.tap,
    this.color,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? tap;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.primary;
    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(9),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: LayoutBuilder(
          builder: (context, b) {
            final wide =
                b.maxWidth > 374 * MediaQuery.textScalerOf(context).scale(1);
            return Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: tint, size: 17),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(subtitle!, style: theme.textTheme.bodySmall),
                      ],
                      if (!wide && trailing != null) ...[
                        const SizedBox(height: 5),
                        trailing!,
                      ],
                    ],
                  ),
                ),
                if (wide && trailing != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: b.maxWidth * .45),
                    child: trailing!,
                  ),
                ],
                if (tap != null) ...[
                  const SizedBox(width: 6),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 15,
                    color: theme.colorScheme.outline,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class Facts extends StatelessWidget {
  const Facts(this.values, {super.key, this.columns = 3});
  final Map<String, String> values;
  final int columns;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return HealthGrid(columns: columns, minimum: 204, spacing: 18, [
      for (final e in values.entries)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr(e.key), style: text.bodySmall),
            const SizedBox(height: 4),
            Text(e.value, style: text.titleSmall),
          ],
        ),
    ]);
  }
}
