import 'package:roomsense/features/devices/domain/device_spec.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'classroom.dart';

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

/// Room and device changes share a clock and a single atomic write so that
/// telemetry can reconstruct membership at either side of every change.
sealed class DirectoryChange {
  const DirectoryChange({
    required this.id,
    required this.at,
    required this.observed,
  });
  final String id;
  final DateTime at, observed;
}

final class RoomChange extends DirectoryChange {
  const RoomChange({
    required super.id,
    required super.at,
    required super.observed,
    required this.replacement,
    required this.devices,
  });
  final RoomInfo? replacement;
  final Set<String> devices;
}

final class DeviceChange extends DirectoryChange {
  const DeviceChange({
    required super.id,
    required super.at,
    required super.observed,
    required this.room,
    required this.active,
    this.registration,
  });
  final DeviceSpec? registration;
  final String? room;
  final bool active;
}

typedef RoomLog = ({DateTime origin, List<DirectoryChange> changes});

abstract interface class RoomStore {
  Future<RoomLog?> read();
  Future<void> write(RoomLog data);
}

class RoomDirectory {
  RoomDirectory(
    Map<String, RoomInfo> rooms,
    Map<String, String> owners, {
    this.classrooms = const {},
  }) : entries = {...rooms},
       assignments = {...owners};
  final Map<String, Classroom> classrooms;
  final Map<String, RoomInfo> entries;
  final Map<String, String?> assignments;
  final archived = <String>{};
  final registrations = <String, DeviceSpec>{};
  final inactive = <String, DateTime>{};
  String get nextDeviceId =>
      'RS-${(assignments.length + 1).toString().padLeft(2, '0')}';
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
    if (selected.any(
      (device) =>
          !assignments.containsKey(device) || inactive.containsKey(device),
    )) {
      return 'Device unavailable';
    }
    return info?.validate(
      active.where((key) => key != id).map((key) => entries[key]!),
    );
  }

  void apply(DirectoryChange change) {
    if (change is DeviceChange) {
      final id = change.id;
      final spec = change.registration;
      if (spec != null) {
        if (id != nextDeviceId ||
            !change.active ||
            assignments.containsKey(id) ||
            spec.error != null) {
          throw const FormatException('Invalid device registration');
        }
        registrations[id] = spec;
        assignments[id] = null;
      } else if (!assignments.containsKey(id)) {
        throw const FormatException('Unknown device');
      }
      if (change.room != null &&
          (!change.active || !active.contains(change.room))) {
        throw const FormatException('Invalid device assignment');
      }
      if (change.active) {
        inactive.remove(id);
      } else {
        inactive[id] = change.observed;
      }
      _move(id, change.room, change.at);
      return;
    }
    final RoomChange(:id, :replacement, :devices, :at) = change as RoomChange;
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
      _move(device, devices.contains(device) ? id : null, at);
    }
  }

  void _move(String device, String? next, DateTime at) {
    final old = assignments[device];
    if (old == next) return;
    moves.putIfAbsent(device, () => [(room: old, at: null)]).add((
      room: next,
      at: at,
    ));
    assignments[device] = next;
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
