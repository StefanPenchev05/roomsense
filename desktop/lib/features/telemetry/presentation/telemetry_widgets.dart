import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/environment.dart';

extension MetricDisplay on Metric {
  Color get color => switch (this) {
    Metric.temperature => const Color(0xFF3876FA),
    Metric.humidity => const Color(0xFF12AC9C),
    Metric.co2 => const Color(0xFF9060E9),
    Metric.noise => const Color(0xFFF29739),
  };

  IconData get icon => switch (this) {
    Metric.temperature => LucideIcons.thermometer,
    Metric.humidity => LucideIcons.droplet,
    Metric.co2 => LucideIcons.wind,
    Metric.noise => LucideIcons.audioLines,
  };

  String format(double value, {bool units = true}) {
    final suffix = !units
        ? ''
        : (this == Metric.noise || this == Metric.co2 ? ' $unit' : unit);
    return '${value.toStringAsFixed(decimals)}$suffix';
  }
}

extension ConditionDisplay on Condition {
  String get label => switch (this) {
    Condition.healthy => 'Healthy',
    Condition.warning => 'Warning',
    Condition.critical => 'Critical',
    Condition.unknown => 'No data',
  };

  Color get color => switch (this) {
    Condition.healthy => const Color(0xFF18B68A),
    Condition.warning => const Color(0xFFF6AB38),
    Condition.critical => const Color(0xFFF45D67),
    Condition.unknown => const Color(0xFF94A3B8),
  };

  Color ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, .32)!
      : Color.lerp(color, Colors.black, this == Condition.warning ? .40 : .30)!;
}

String clock(DateTime time, {bool seconds = false}) {
  String part(int n) => n.toString().padLeft(2, '0');
  return '${part(time.hour)}:${part(time.minute)}${seconds ? ':${part(time.second)}' : ''}';
}

String timestamp(DateTime time) =>
    '${time.day}/${time.month}/${time.year} · ${clock(time, seconds: true)}';

String activeAlertCount(int count) =>
    '$count active alert${count == 1 ? '' : 's'}';

String age(DateTime time, DateTime now) {
  final difference = now.difference(time);
  if (difference.inMinutes < 1) return 'Just now';
  if (difference.inHours < 1) return '${difference.inMinutes}m ago';
  if (difference.inDays < 1) return '${difference.inHours}h ago';
  return '${difference.inDays}d ago';
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(17));
    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Color(0x07243867),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected || MediaQuery.highContrastOf(context)
                ? colors.primary
                : colors.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : Semantics(
                button: true,
                selected: selected,
                child: InkWell(
                  onTap: onTap,
                  hoverColor: colors.primary.withValues(alpha: .04),
                  child: content,
                ),
              ),
      ),
    );
  }
}

class PanelTitle extends StatelessWidget {
  const PanelTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: 17,
            letterSpacing: -.45,
            fontWeight: FontWeight.w600,
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class Dot extends StatelessWidget {
  const Dot(this.condition, {super.key, this.size = 8});
  final Condition condition;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: condition.color),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.condition, {super.key});
  final Condition condition;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: condition.color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Dot(condition, size: 6),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            condition.label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: condition.ink(context), fontSize: 11.5),
          ),
        ),
      ],
    ),
  );
}

class LinkButton extends StatelessWidget {
  const LinkButton(this.label, this.action, {super.key});
  final String label;
  final VoidCallback action;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: action,
    style: TextButton.styleFrom(
      minimumSize: const Size(32, 32),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: Theme.of(context).textTheme.labelMedium,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text(label)),
        const SizedBox(width: 5),
        const Icon(LucideIcons.arrowUpRight, size: 14),
      ],
    ),
  );
}
