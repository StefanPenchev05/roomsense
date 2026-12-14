import 'package:roomsense/features/devices/domain/device_spec.dart';
import 'package:roomsense/features/users/domain/access.dart';

import '../domain/room_directory.dart';

/// The directory is rebuilt from the same edits on launch and after a save.
/// The live directory changes only when the entire write has succeeded.
class RoomService {
  RoomService(
    this._seed,
    this.store, {
    required DateTime origin,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       directory = _seed(),
       log = (origin: origin, changes: const []);
  final RoomDirectory Function() _seed;
  final RoomStore? store;
  final DateTime Function() _clock;
  PermissionCheck? authorize;
  RoomDirectory directory;
  RoomLog log;
  bool recovered = false, saving = false;
  Future<void>? _opening;

  Future<void> restore() => _opening ??= _restore();
  RoomDirectory _replay(RoomLog data) {
    final next = _seed();
    DateTime? previous;
    for (final edit in data.changes) {
      if (!edit.at.isAfter(edit.observed) ||
          (previous != null && edit.observed.isBefore(previous))) {
        throw const FormatException('Invalid room history');
      }
      next.apply(edit);
      previous = edit.at;
    }
    return next;
  }

  Future<void> _restore() async {
    try {
      final data = await store?.read();
      if (data != null) {
        directory = _replay(data);
        log = data;
      }
    } on FormatException {
      recovered = true;
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<String> save({
    String? id,
    required RoomInfo? info,
    required Set<String> devices,
    required DateTime observed,
  }) => _write(observed, (at, boundary) {
    _require(
      id == null
          ? Permission.create
          : info == null
          ? Permission.archive
          : Permission.edit,
    );
    if (info != null) {
      final before = directory.entries[id]?.overrides ?? const {};
      if (before.length != info.overrides.length ||
          before.keys.any((m) => before[m] != info.overrides[m])) {
        _require(Permission.thresholds);
      }
      final assigned = id == null ? <String>{} : directory.devicesFor(id);
      if (assigned.length != devices.length || !assigned.containsAll(devices)) {
        _require(Permission.assign);
      }
    }
    final key = id ?? 'room-${directory.entries.length + 1}';
    if (id != null && !directory.entries.containsKey(id)) {
      throw StateError('Unknown room');
    }
    return RoomChange(
      id: key,
      replacement: info,
      devices: Set.unmodifiable(devices),
      at: at,
      observed: boundary,
    );
  });

  Future<String> register(
    DeviceSpec spec, {
    String? room,
    required DateTime observed,
  }) => _write(observed, (at, boundary) {
    _require(Permission.manageDevices);
    if (room != null) _require(Permission.assign);
    return DeviceChange(
      id: directory.nextDeviceId,
      registration: spec,
      room: room,
      active: true,
      observed: boundary,
      at: at,
    );
  });

  Future<String> assign(
    String id,
    String? room, {
    required DateTime observed,
  }) => _write(observed, (at, boundary) {
    _require(Permission.assign);
    if (directory.inactive.containsKey(id)) throw StateError('Inactive device');
    return DeviceChange(
      id: id,
      room: room,
      active: true,
      observed: boundary,
      at: at,
    );
  });

  Future<String> setDeviceActive(
    String id,
    bool active, {
    required DateTime observed,
  }) => _write(observed, (at, boundary) {
    _require(Permission.manageDevices);
    if (!active && directory.assignments[id] != null) {
      _require(Permission.assign);
    }
    if (active != directory.inactive.containsKey(id)) {
      throw StateError('Device status changed');
    }
    return DeviceChange(
      id: id,
      room: null,
      active: active,
      observed: boundary,
      at: at,
    );
  });

  void _require(Permission p) {
    if (authorize?.call(p) == false) throw AccessFailure.denied;
  }

  Future<String> _write(
    DateTime observed,
    DirectoryChange Function(DateTime, DateTime) create,
  ) async {
    if (saving) throw StateError('Save in progress');
    saving = true;
    try {
      final session = authorize;
      await restore();
      if (session != authorize) throw AccessFailure.denied;
      final now = _clock();
      final previous = log.changes.lastOrNull?.at;
      final boundary = previous != null && previous.isAfter(observed)
          ? previous
          : observed;
      final at = now.isAfter(boundary)
          ? now
          : boundary.add(const Duration(microseconds: 1));
      final change = create(at, boundary);
      final RoomLog data = (
        origin: log.origin,
        changes: [...log.changes, change],
      );
      final next = _replay(data);
      await store?.write(data);
      directory = next;
      log = data;
      recovered = false;
      return change.id;
    } finally {
      saving = false;
    }
  }
}
