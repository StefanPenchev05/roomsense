import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/alert_filter.dart';
import 'alert_controller.dart';
import 'alert_detail.dart';
import 'alert_filters.dart';
import 'alert_scope.dart';
import 'alert_widgets.dart';

class AlertList extends StatefulWidget {
  const AlertList({super.key, required this.request});
  final AlertRequest request;
  @override
  State<AlertList> createState() => _AlertListState();
}

class _AlertListState extends State<AlertList> {
  final search = TextEditingController();
  final selected = <int>{};
  late final history = widget.request.tab == AlertTab.history;
  late AlertFilter query = AlertFilter(
    category: widget.request.category,
    room: widget.request.room,
    device: widget.request.device,
    sensor: widget.request.sensor,
    metric: widget.request.metric,
    from: widget.request.from,
    until: widget.request.until,
    active: history ? (widget.request.from == null ? false : null) : true,
  );
  late bool filters =
      history ||
      widget.request.room != null ||
      widget.request.category != null ||
      widget.request.device != null ||
      widget.request.sensor != null ||
      widget.request.metric != null;
  int limit = 20;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void change() => setState(() {
    selected.clear();
    limit = 20;
  });
  void clear() {
    search.clear();
    query = AlertFilter(active: history ? false : true);
    change();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AlertScope.of(context);
    final model = scope.model;
    final records = model.records;
    final theme = Theme.of(context);
    final active = records.where((r) => r.active).toList();
    final ack = active
        .where((a) => a.acknowledgements.containsKey(model.user))
        .length;
    final rows = query.apply(records, model.user, DateTime.now(), context.tr);
    final eligible = {
      for (final r in rows)
        if (model.canAcknowledge &&
            r.active &&
            !r.acknowledgements.containsKey(model.user))
          r.id,
    };
    final batch = selected.intersection(eligible);
    final empty = history
        ? records.every((e) => e.active) && query.active == false
        : active.isEmpty;
    final reset = TextButton(
      onPressed: clear,
      child: Text(context.tr('Clear filters')),
    );
    final list = Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  controller: search,
                  onChanged: (v) {
                    query.search = v;
                    change();
                  },
                  style: theme.textTheme.bodyMedium,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.tr('Search alerts'),
                    prefixIcon: const Icon(LucideIcons.search, size: 17),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.tr('Clear search'),
                            icon: const Icon(LucideIcons.x, size: 16),
                            onPressed: () {
                              search.clear();
                              query.search = '';
                              change();
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() => filters = !filters),
                    icon: Icon(
                      filters ? LucideIcons.chevronUp : LucideIcons.listFilter,
                      size: 16,
                    ),
                    label: Text(context.tr('Filters')),
                  ),
                  ChoiceButton<AlertOrder>(
                    icon: LucideIcons.arrowUpDown,
                    label: context.tr(query.order.label),
                    hint: context.tr('Sort alerts'),
                    selected: query.order,
                    choices: {
                      for (final o in AlertOrder.values) o: context.tr(o.label),
                    },
                    onSelect: (v) => setState(() => query.order = v!),
                  ),
                ],
              ),
            ],
          ),
          if (filters) ...[
            space,
            AlertFilters(query, change, history: history),
            Align(alignment: Alignment.centerLeft, child: reset),
          ],
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 6,
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (eligible.isNotEmpty)
                    Checkbox(
                      semanticLabel: context.tr(
                        'Select all unacknowledged alerts',
                      ),
                      tristate: true,
                      value: batch.isEmpty
                          ? false
                          : batch.length == eligible.length
                          ? true
                          : null,
                      onChanged: (_) => setState(() {
                        if (batch.length == eligible.length) {
                          selected.clear();
                        } else {
                          selected.addAll(eligible);
                        }
                      }),
                    ),
                  Flexible(
                    child: Text(
                      history
                          ? context.tr('Alert history ({0})', {
                              '0': rows.length,
                            })
                          : context.tr('Recent alerts ({0})', {
                              '0': rows.length,
                            }),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              if (batch.isNotEmpty)
                FilledButton.icon(
                  icon: const Icon(LucideIcons.checkCheck, size: 16),
                  label: Text(
                    context.tr('Acknowledge ({0})', {'0': batch.length}),
                  ),
                  onPressed: model.canSave
                      ? () async {
                          final ok = await saveAlertChange(
                            context,
                            model.acknowledge(batch),
                          );
                          if (mounted && ok) setState(selected.clear);
                        }
                      : null,
                )
              else if (!history)
                Text(
                  context.tr('{0} unacknowledged · {1} acknowledged', {
                    '0': active.length - ack,
                    '1': ack,
                  }),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            AlertEmpty(
              empty
                  ? (history ? 'No historical alerts' : 'No active alerts')
                  : 'No matching alerts',
              icon: empty ? LucideIcons.circleCheck : LucideIcons.search,
              action: empty || filters ? null : reset,
            ),
          for (final r in rows.take(limit)) ...[
            const Divider(),
            _AlertRow(
              key: ValueKey(r.id),
              record: r,
              selected: batch.contains(r.id),
              onSelect: eligible.contains(r.id)
                  ? (v) => setState(() {
                      if (v == true) {
                        selected.add(r.id);
                      } else {
                        selected.remove(r.id);
                      }
                    })
                  : null,
            ),
          ],
          if (rows.length > limit)
            TextButton(
              onPressed: () => setState(() => limit += 20),
              child: Text(context.tr('Show more')),
            ),
        ],
      ),
    );
    if (history) return list;
    final insights = _Attention(
      onFilter: (room, device) {
        clear();
        query.room = room;
        query.device = device;
        filters = true;
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AlertSummary((level) {
          clear();
          query.severity = level;
          filters = level != null;
        }),
        space,
        LayoutBuilder(
          builder: (context, b) =>
              b.maxWidth >= 1010 * MediaQuery.textScalerOf(context).scale(1)
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: list),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: (b.maxWidth * .274).clamp(280, 350),
                      child: insights,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [list, space, insights],
                ),
        ),
      ],
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({
    super.key,
    required this.record,
    required this.selected,
    required this.onSelect,
  });
  final AlertRecord record;
  final bool selected;
  final ValueChanged<bool?>? onSelect;
  @override
  Widget build(BuildContext context) {
    final r = record;
    final f = r.latest;
    final scope = AlertScope.of(context);
    final model = scope.model;
    final theme = Theme.of(context);
    final ack = r.acknowledgements.containsKey(model.user);
    final action = onSelect == null
        ? null
        : IconButton(
            tooltip: context.tr('Acknowledge'),
            icon: const Icon(LucideIcons.checkCheck, size: 18),
            onPressed: model.canSave
                ? () => saveAlertChange(context, model.acknowledge([r.id]))
                : null,
          );
    return InkWell(
      onTap: () => showAlert(context, scope, r.id),
      borderRadius: BorderRadius.circular(9),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: LayoutBuilder(
          builder: (context, b) {
            final wide =
                b.maxWidth >= 575 * MediaQuery.textScalerOf(context).scale(1);
            final title = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr(f.title), style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(association(context, f), style: theme.textTheme.bodySmall),
                if (f.value != null)
                  Text(
                    measurement(context, f),
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            );
            final status = Column(
              crossAxisAlignment: wide
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    !r.active
                        ? 'Resolved'
                        : r.resolvingSince != null
                        ? 'Recovering'
                        : ack
                        ? 'Acknowledged'
                        : 'Unacknowledged',
                  ),
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  context.display.timestamp(r.resolved ?? r.created),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            );
            final check = onSelect == null
                ? SizedBox(
                    width: 40,
                    child: Icon(
                      ack ? LucideIcons.checkCheck : LucideIcons.circleCheck,
                      size: 17,
                      color: theme.colorScheme.outline,
                    ),
                  )
                : Checkbox(
                    value: selected,
                    onChanged: onSelect,
                    semanticLabel: context.tr('Select {0}', {
                      '0': context.tr(f.title),
                    }),
                  );
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [check, SeverityTag(r.severity), ?action],
                  ),
                  title,
                  const SizedBox(height: 8),
                  status,
                ],
              );
            }
            return Row(
              children: [
                check,
                const SizedBox(width: 6),
                Expanded(flex: 5, child: title),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SeverityTag(r.severity),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(flex: 4, child: status),
                SizedBox(
                  width: 44,
                  child:
                      action ?? const Icon(LucideIcons.chevronRight, size: 16),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Attention extends StatelessWidget {
  const _Attention({required this.onFilter});
  final void Function(String?, String?) onFilter;

  @override
  Widget build(BuildContext context) {
    final scope = AlertScope.of(context);
    final data = scope.model.records;
    final theme = Theme.of(context);
    final rooms = <String, String>{};
    final devices = <String, String>{};
    final repeats = <String, AlertRecord>{};
    for (final r in data.where((r) => r.active)) {
      final f = r.latest;
      if (f.roomId != null) rooms[f.roomId!] = f.roomName!;
      if (f.deviceId != null) devices[f.deviceId!] = f.deviceId!;
    }
    for (final r in data) {
      if (r.occurrence > 1) repeats[r.origin.key] = r;
    }
    final recurring = repeats.values.toList()
      ..sort((a, b) => b.occurrence.compareTo(a.occurrence));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PanelTitle(context.tr('Needs attention')),
              for (final group in [rooms, devices]) ...[
                space,
                Text(
                  context.tr(group == rooms ? 'Rooms' : 'Devices'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                if (group.isEmpty)
                  Text(context.tr('None'), style: theme.textTheme.bodySmall),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    for (final e in group.entries)
                      ActionChip(
                        avatar: Icon(
                          group == rooms
                              ? LucideIcons.doorOpen
                              : LucideIcons.cpu,
                          size: 14,
                        ),
                        label: Text(e.value, overflow: TextOverflow.ellipsis),
                        onPressed: () => onFilter(
                          group == rooms ? e.key : null,
                          group == devices ? e.key : null,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        space,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PanelTitle(context.tr('Recurring problems')),
              if (recurring.isEmpty) ...[
                space,
                Text(
                  context.tr('No repeated problems'),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              for (final r in recurring.take(5))
                InkWell(
                  onTap: () => showAlert(context, scope, r.id),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(r.origin.title),
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                association(context, r.origin),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '×${r.occurrence}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
