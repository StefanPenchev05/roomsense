import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/rooms/presentation/widgets/room_editor.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction;
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'alert_controller.dart';
import 'alert_scope.dart';
import 'alert_widgets.dart';
import 'rule_editor.dart';

class RuleList extends StatefulWidget {
  const RuleList({super.key});
  @override
  State<RuleList> createState() => _RuleListState();
}

class _RuleListState extends State<RuleList> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final scope = AlertScope.of(context);
    final directory = RoomScope.of(context);
    final model = scope.model;
    final rooms = model.feed.snapshot?.rooms ?? <Room>[];
    final room =
        rooms.where((r) => r.id == selected).firstOrNull ?? rooms.firstOrNull;
    final rules = model.book.rules;
    final theme = Theme.of(context).textTheme;
    Future<void> edit([AlertRule? rule]) => showDialog<void>(
      context: context,
      builder: (_) => RuleEditor(model: model, rule: rule),
    );
    Future<void> remove([AlertRule? rule]) async {
      final ok = await confirmAction(
        context,
        rule == null ? 'Restore default rules?' : 'Remove rule?',
        rule == null
            ? 'Custom rules will be removed. Room thresholds and history will stay unchanged.'
            : 'The next matching rule will apply. Past alerts will stay in history.',
        rule == null ? 'Restore defaults' : 'Remove',
      );
      if (!ok || !context.mounted) return;
      await saveAlertChange(
        context,
        model.setRules(
          rule == null ? AlertRule.defaults() : [...rules]
            ..remove(rule),
        ),
      );
    }

    Future<void> thresholds() async {
      if (directory.resumeSimulation != null) {
        await directory.resumeSimulation!();
      }
      if (!context.mounted || model.feed.failed) return;
      final id = await showDialog<String>(
        context: context,
        builder: (_) => RoomEditor(
          service: directory.service!,
          feed: model.feed,
          room: room,
          initialTab: 2,
        ),
      );
      if (context.mounted && id != null) scope.refresh();
    }

    String bands(Metric m) {
      final (lc, lw, hw, hc) = room!.bands(m);
      String fmt(double v) => context.display.format(m, v);
      return [
        '${context.tr('Warning')}  ${m.twoSided ? '< ${fmt(lw)}  ·  ' : ''}≥ ${fmt(hw)}',
        '${context.tr('Critical')}  ${m.twoSided ? '< ${fmt(lc)}  ·  ' : ''}≥ ${fmt(hc)}',
      ].join('\n');
    }

    Widget row(AlertRule r) {
      final name = context.tr(r.metric?.label ?? r.type.label);
      final target = [
        if (r.roomId != null)
          rooms.where((a) => a.id == r.roomId).firstOrNull?.name ?? r.roomId!,
        ?r.deviceId,
      ];
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: theme.titleSmall),
          Text(
            r.custom ? target.join(' · ') : context.tr('Default rule'),
            style: theme.bodySmall,
          ),
        ],
      );
      final timing = Text(
        context.tr('Trigger after {0} s · Recover after {1} s', {
          '0': r.delay,
          '1': r.recovery,
        }),
        style: theme.bodyMedium,
      );
      final badge = r.metric != null && r.severity == Severity.warning
          ? Text(context.tr('Warning and critical'), style: theme.labelMedium)
          : SeverityTag(r.severity);
      final actions = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconButton(
            onPressed: model.canSave ? () => edit(r) : null,
            tooltip: context.tr('Edit rule'),
            icon: const Icon(LucideIcons.pencil, size: 16),
          ),
          if (r.custom)
            IconButton(
              onPressed: model.canSave ? () => remove(r) : null,
              tooltip: context.tr('Remove rule'),
              icon: const Icon(LucideIcons.trash2, size: 16),
            ),
          Semantics(
            label: context.tr('Enable {0}', {'0': name}),
            child: Switch(
              value: r.enabled,
              onChanged: model.canSave
                  ? (v) => saveAlertChange(
                      context,
                      model.setRules([
                        for (final a in rules) a == r ? r.toggle(v) : a,
                      ]),
                    )
                  : null,
            ),
          ),
        ],
      );
      return LayoutBuilder(
        builder: (context, b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: b.maxWidth >= 820 * MediaQuery.textScalerOf(context).scale(1)
              ? Row(
                  children: [
                    Expanded(flex: 4, child: details),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: badge,
                      ),
                    ),
                    Expanded(flex: 5, child: timing),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    details,
                    const SizedBox(height: 8),
                    badge,
                    timing,
                    actions,
                  ],
                ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(context.tr('Alert rules'), style: theme.titleMedium),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: model.canSave ? () => remove() : null,
                        child: Text(context.tr('Restore defaults')),
                      ),
                      FilledButton.icon(
                        onPressed:
                            model.canSave &&
                                (rooms.isNotEmpty ||
                                    model
                                            .feed
                                            .snapshot
                                            ?.activeInventory
                                            .isNotEmpty ==
                                        true)
                            ? () => edit()
                            : null,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: Text(context.tr('Create rule')),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'Device rules take priority over room rules. The most specific rule applies, even when disabled.',
                ),
                style: theme.bodyMedium,
              ),
              for (final r in rules.where((r) => r.custom)) ...[
                const Divider(),
                row(r),
              ],
            ],
          ),
        ),
        space,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                spacing: 8,
                children: [
                  Text(context.tr('Room thresholds'), style: theme.titleMedium),
                  if (room != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceButton<String>(
                          icon: LucideIcons.doorOpen,
                          label: room.name,
                          hint: context.tr('Room'),
                          choices: {for (final r in rooms) r.id: r.name},
                          selected: room.id,
                          onSelect: (v) => setState(() => selected = v),
                        ),
                        OutlinedButton(
                          onPressed:
                              directory.service != null &&
                                  !model.feed.failed &&
                                  model.feed.snapshot?.online == true
                              ? thresholds
                              : null,
                          child: Text(context.tr('Edit thresholds')),
                        ),
                      ],
                    ),
                ],
              ),
              space,
              if (room == null)
                Text(context.tr('No rooms available'))
              else
                Wrap(
                  spacing: 18,
                  runSpacing: 12,
                  children: [
                    for (final m in Metric.values)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(context.tr(m.label), style: theme.titleSmall),
                          Text(bands(m), style: theme.bodySmall),
                        ],
                      ),
                  ],
                ),
            ],
          ),
        ),
        for (final category in AlertCategory.values) ...[
          space,
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelTitle(context.tr(category.label)),
                const SizedBox(height: 10),
                for (final r in rules.where(
                  (r) => !r.custom && r.type.category == category,
                )) ...[const Divider(), row(r)],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
