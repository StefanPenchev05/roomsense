import 'package:roomsense/features/telemetry/domain/environment.dart';

enum RoomKind {
  meeting('Meeting room'),
  office('Office'),
  lab('Laboratory'),
  studio('Studio'),
  library('Library'),
  lounge('Lounge'),
  classroom('Classroom'),
  other('Other');

  const RoomKind(this.label);
  final String label;
}

class RoomInfo {
  const RoomInfo(
    this.name,
    this.kind, {
    this.description = '',
    this.location = '',
    this.code = '',
    this.overrides = const {},
  });
  final String name, description, location, code;
  final RoomKind kind;
  final Map<Metric, Bands> overrides;

  String? validate(Iterable<RoomInfo> others) {
    if (name.trim().isEmpty ||
        name.trim() != name ||
        name.length > 64 ||
        RegExp(r'[\x00-\x1f]').hasMatch(name)) {
      return 'Enter a room name of up to 64 characters.';
    }
    if (others.any((r) => r.name.toLowerCase() == name.toLowerCase())) {
      return 'This room name is already in use.';
    }
    if (code.length > 18 || location.length > 100 || description.length > 320) {
      return 'Shorten the room details.';
    }
    if (code.isNotEmpty &&
        others.any((r) => r.code.toLowerCase() == code.toLowerCase())) {
      return 'This room code is already in use.';
    }
    if (overrides.entries.any((e) => !e.key.validBands(e.value))) {
      return 'Check the threshold values.';
    }
    return null;
  }
}

/// One atomic change. A null replacement retires the room and frees its devices.
typedef RoomChange = ({
  String id,
  RoomInfo? replacement,
  Set<String> devices,
  DateTime at,
  DateTime observed,
});
typedef RoomLog = ({DateTime origin, List<RoomChange> changes});

abstract interface class RoomStore {
  Future<RoomLog?> read();
  Future<void> write(RoomLog data);
}

class RoomDirectory {
  RoomDirectory(Map<String, RoomInfo> rooms, Map<String, String> owners)
    : entries = {...rooms},
      assignments = {...owners};
  final Map<String, RoomInfo> entries;
  final Map<String, String?> assignments;
  final archived = <String>{};
  final limits = <String, List<LimitRevision>>{};
  final moves = <String, List<({String? room, DateTime? at})>>{};
  Iterable<String> get active =>
      entries.keys.where((id) => !archived.contains(id));
  Set<String> devicesFor(String id) => {
    for (final e in assignments.entries)
      if (e.value == id) e.key,
  };

  String? validate(String id, RoomInfo? info, Set<String> selected) {
    if (archived.contains(id) ||
        (!entries.containsKey(id) && id != 'room-${entries.length + 1}') ||
        !RegExp(r'^room-[0-9]+$').hasMatch(id) ||
        (info == null && (!entries.containsKey(id) || selected.isNotEmpty))) {
      return 'Room unavailable';
    }
    if (selected.any((device) => !assignments.containsKey(device))) {
      return 'Device unavailable';
    }
    return info?.validate(
      active.where((key) => key != id).map((key) => entries[key]!),
    );
  }

  void apply(RoomChange change) {
    final (:id, :replacement, :devices, :at, observed: _) = change;
    final error = validate(id, replacement, devices);
    if (error != null) throw FormatException(error);
    if (replacement == null) {
      archived.add(id);
    } else {
      final previous = entries[id]?.overrides ?? const <Metric, Bands>{};
      if (Metric.values.any((m) => previous[m] != replacement.overrides[m])) {
        limits.putIfAbsent(id, () => []).add((
          since: at,
          overrides: replacement.overrides,
        ));
      }
      entries[id] = replacement;
    }
    for (final device in {...devicesFor(id), ...devices}) {
      final old = assignments[device];
      final next = devices.contains(device) ? id : null;
      if (old == next) continue;
      moves.putIfAbsent(device, () => [(room: old, at: null)]).add((
        room: next,
        at: at,
      ));
      assignments[device] = next;
    }
  }

  List<Occupancy> intervals(String device, String room) {
    final history = moves[device];
    if (history == null) return [];
    return [
      for (final (i, span) in history.indexed)
        if (span.room == room)
          (
            start: span.at,
            end: i + 1 < history.length ? history[i + 1].at : null,
          ),
    ];
  }
}
