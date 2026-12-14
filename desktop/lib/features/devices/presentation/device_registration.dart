import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:roomsense/features/rooms/application/room_service.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/device_spec.dart';

class DeviceRegistration extends StatefulWidget {
  const DeviceRegistration({
    super.key,
    required this.service,
    required this.feed,
  });
  final RoomService service;
  final TelemetryFeed feed;
  @override
  State<DeviceRegistration> createState() => _RegistrationState();
}

class _RegistrationState extends State<DeviceRegistration> {
  final metrics = <Metric>{Metric.temperature, Metric.humidity};
  String name = '';
  String? room, error;
  bool busy = false;
  Future<void> save() async {
    if (busy) return;
    final spec = DeviceSpec(name.trim(), metrics);
    if (spec.error != null) {
      setState(() => error = spec.error);
      return;
    }
    final data = widget.feed.snapshot;
    if (data == null || widget.feed.cached || data.timestamps.isEmpty) {
      setState(() => error = 'Device inventory unavailable');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.service.register(spec, room: room, observed: data.syncedAt);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e is AccessFailure
              ? e.message
              : 'Couldn’t save device changes. Try again.';
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final directory = widget.service.directory;
    final theme = Theme.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!busy) Navigator.of(context).pop();
        },
      },
      child: PopScope(
        canPop: !busy,
        child: AlertDialog(
          insetPadding: const EdgeInsets.all(14),
          scrollable: true,
          title: Text(context.tr('Register device')),
          content: SizedBox(
            width: 405,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr('Simulated device · {0}', {
                    '0': directory.nextDeviceId,
                  }),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('device-name'),
                  enabled: !busy,
                  autofocus: true,
                  maxLength: 48,
                  decoration: InputDecoration(
                    labelText: context.tr('Device name'),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() {
                    name = v;
                    error = null;
                  }),
                  onSubmitted: (_) => save(),
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr('Measurements'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final m in Metric.values)
                      FilterChip(
                        label: Text(context.tr(m.label)),
                        selected: metrics.contains(m),
                        onSelected: busy
                            ? null
                            : (v) => setState(() {
                                if (v) {
                                  metrics.add(m);
                                } else {
                                  metrics.remove(m);
                                }
                                error = null;
                              }),
                      ),
                  ],
                ),
                if (context.can(Permission.assign)) ...[
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 8,
                    children: [
                      Text(
                        context.tr('Room'),
                        style: theme.textTheme.titleSmall,
                      ),
                      IgnorePointer(
                        ignoring: busy,
                        child: ChoiceButton<String>(
                          label:
                              directory.entries[room]?.name ??
                              context.tr('Unassigned'),
                          hint: context.tr('Room'),
                          icon: LucideIcons.doorOpen,
                          choices: {
                            for (final id in directory.active)
                              id: directory.entries[id]!.name,
                          },
                          all: context.tr('Unassigned'),
                          selected: room,
                          onSelect: (v) => setState(() => room = v),
                        ),
                      ),
                    ],
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      context.tr(error!),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(context.tr(busy ? 'Saving…' : 'Register')),
            ),
          ],
        ),
      ),
    );
  }
}
