import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'alert_controller.dart';
import 'alert_widgets.dart';

class RuleEditor extends StatefulWidget {
  const RuleEditor({super.key, required this.model, this.rule});
  final AlertController model;
  final AlertRule? rule;
  @override
  State<RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<RuleEditor> {
  late final initial =
      widget.rule ?? AlertRule(AlertType.threshold, metric: Metric.temperature);
  late AlertType type = initial.type;
  late Metric? metric = initial.metric;
  late String? room = initial.roomId, device = initial.deviceId;
  late Severity level = initial.severity;
  late bool enabled = initial.enabled;
  late final delay = TextEditingController(text: initial.delay.toString());
  late final recovery = TextEditingController(
    text: initial.recovery.toString(),
  );
  bool saving = false;
  String? error;
  bool get custom => widget.rule == null || initial.custom;
  bool get environmental => type == AlertType.threshold;
  @override
  void dispose() {
    delay.dispose();
    recovery.dispose();
    super.dispose();
  }

  Map<String, String> get devices {
    final data = widget.model.feed.snapshot;
    final options = room == null
        ? data?.activeInventory
        : data?.rooms.where((r) => r.id == room).firstOrNull?.devices;
    return {
      for (final d in options ?? <Device>[])
        if (metric == null || d.metrics.contains(metric)) d.id: d.id,
    };
  }

  Future<void> save() async {
    final rules = widget.model.book.rules;
    final rule = AlertRule(
      type,
      roomId: room,
      deviceId: device,
      metric: metric,
      enabled: enabled,
      severity: level,
      delay: int.tryParse(delay.text, radix: 10) ?? -1,
      recovery: int.tryParse(recovery.text, radix: 10) ?? -1,
    );
    void fail(String text) => setState(() => error = text);
    if (!rule.valid) return fail('Enter whole seconds from 0 to 86400.');
    if (custom && !rule.custom) return fail('Choose a room or device.');
    if (device != null && !devices.containsKey(device) ||
        room != null &&
            widget.model.feed.snapshot?.rooms.any((r) => r.id == room) !=
                true) {
      return fail('Choose an available room or device.');
    }
    if (rules.any((r) => r != widget.rule && r.key == rule.key)) {
      return fail('A rule already exists for this selection.');
    }
    setState(() => saving = true);
    final ok = await widget.model.setRules([
      for (final r in rules) r == widget.rule ? rule : r,
      if (widget.rule == null) rule,
    ]);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        saving = false;
        error = 'Couldn’t save changes. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = {
      for (final r in widget.model.feed.snapshot?.rooms ?? <Room>[])
        r.id: r.name,
    };
    final theme = Theme.of(context);
    Widget field(String label, TextEditingController controller) => SizedBox(
      width: 240,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: context.tr(label),
          suffixText: 's',
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return AlertDialog(
      scrollable: true,
      title: Text(
        context.tr(widget.rule == null ? 'Create rule' : 'Edit rule'),
      ),
      content: SizedBox(
        width: 525,
        child: IgnorePointer(
          ignoring: saving,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (custom) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceButton<AlertType>(
                      label: context.tr(type.label),
                      hint: context.tr('Condition'),
                      icon: LucideIcons.activity,
                      choices: {
                        for (final t in AlertType.values)
                          if (t.category != AlertCategory.infrastructure)
                            t: context.tr(t.label),
                      },
                      selected: type,
                      onSelect: (v) => setState(() {
                        type = v!;
                        metric = environmental ? Metric.temperature : null;
                        level = type.level;
                        device = null;
                      }),
                    ),
                    if (environmental)
                      ChoiceButton<Metric>(
                        label: context.tr(metric!.label),
                        hint: context.tr('Measurement'),
                        icon: LucideIcons.gauge,
                        choices: {
                          for (final m in Metric.values) m: context.tr(m.label),
                        },
                        selected: metric,
                        onSelect: (v) => setState(() {
                          metric = v;
                          device = null;
                        }),
                      ),
                  ],
                ),
                space,
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceButton<String>(
                      label: rooms[room] ?? room ?? context.tr('All rooms'),
                      hint: context.tr('Room'),
                      icon: LucideIcons.doorOpen,
                      choices: rooms,
                      selected: room,
                      all: context.tr('All rooms'),
                      onSelect: (v) => setState(() {
                        room = v;
                        device = null;
                      }),
                    ),
                    ChoiceButton<String>(
                      label: device ?? context.tr('All devices'),
                      hint: context.tr('Device'),
                      icon: LucideIcons.cpu,
                      choices: devices,
                      selected: device,
                      all: context.tr('All devices'),
                      onSelect: (v) => setState(() => device = v),
                    ),
                  ],
                ),
              ] else
                Text(
                  context.tr(metric?.label ?? type.label),
                  style: theme.textTheme.titleMedium,
                ),
              space,
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    context.tr(environmental ? 'Minimum severity' : 'Severity'),
                  ),
                  ChoiceButton<Severity>(
                    label: context.tr(level.label),
                    hint: context.tr('Severity'),
                    icon: level.icon,
                    selected: level,
                    choices: {
                      for (final s in Severity.values)
                        if (!environmental || s != Severity.info)
                          s: context.tr(s.label),
                    },
                    onSelect: (v) => setState(() => level = v!),
                  ),
                ],
              ),
              space,
              Text(
                context.tr(
                  'Set how long the condition must persist to open an alert and how long it must stay clear to resolve it.',
                ),
                style: theme.textTheme.bodyMedium,
              ),
              space,
              Wrap(
                spacing: 12,
                runSpacing: 14,
                children: [
                  field('Minimum duration', delay),
                  field('Recovery time', recovery),
                ],
              ),
              space,
              Row(
                children: [
                  Expanded(child: Text(context.tr('Enabled'))),
                  Switch(
                    value: enabled,
                    onChanged: (v) => setState(() => enabled = v),
                  ),
                ],
              ),
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(error!),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: saving ? null : save,
          child: Text(context.tr(saving ? 'Saving…' : 'Save rule')),
        ),
      ],
    );
  }
}
