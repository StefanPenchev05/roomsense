import 'package:roomsense/features/telemetry/domain/environment.dart';

enum DeviceFilter {
  attention('Needs attention'),
  free('Unassigned'),
  inactive('Inactive');

  const DeviceFilter(this.label);
  final String label;
}

typedef InventoryEntry = ({Device device, Room? room, LinkState status});

/// One projection of the current snapshot for both counts and controls.
/// Identity and assignment always come from the snapshot being displayed.
class Inventory {
  Inventory(
    Snapshot data,
    DateTime now, {
    required bool cached,
    required Iterable<String> registered,
  }) {
    final owners = {
      for (final r in data.rooms)
        for (final d in r.devices) d.id: r,
    };
    final order = {for (final (i, id) in registered.indexed) id: i};
    for (final d in data.inventory) {
      entries.add((
        device: d,
        room: owners[d.id],
        status: d.linkAt(now, unknown: cached),
      ));
    }
    entries.sort((a, b) {
      final fresh = (order[b.device.id] ?? -1).compareTo(
        order[a.device.id] ?? -1,
      );
      return fresh != 0 ? fresh : a.device.id.compareTo(b.device.id);
    });
  }
  final entries = <InventoryEntry>[];
  int get online => entries.where((e) => e.status == LinkState.online).length;
  List<InventoryEntry> select(
    DeviceFilter? filter,
    String query,
    String Function(String) tr,
  ) {
    final text = query.trim().toLowerCase();
    return entries.where((e) {
      final matches = switch (filter) {
        DeviceFilter.attention =>
          e.status == LinkState.silent || e.status == LinkState.offline,
        DeviceFilter.free => e.device.active && e.room == null,
        DeviceFilter.inactive => !e.device.active,
        null => true,
      };
      return matches &&
          (text.isEmpty ||
              [
                e.device.id,
                tr(e.device.name),
                e.room?.name ?? '',
                for (final metric in e.device.metrics) tr(metric.label),
              ].join(' ').toLowerCase().contains(text));
    }).toList();
  }
}
