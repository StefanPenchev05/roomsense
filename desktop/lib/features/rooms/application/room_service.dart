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
  }) async {
    if (saving) throw StateError('Save in progress');
    saving = true;
    try {
      await restore();
      void require(Permission p) {
        if (authorize?.call(p) == false) throw AccessFailure.denied;
      }

      require(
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
          require(Permission.thresholds);
        }
        final assigned = id == null ? <String>{} : directory.devicesFor(id);
        if (assigned.length != devices.length ||
            !assigned.containsAll(devices)) {
          require(Permission.assign);
        }
      }
      final key = id ?? 'room-${directory.entries.length + 1}';
      if (id != null && !directory.entries.containsKey(id)) {
        throw StateError('Unknown room');
      }
      final now = _clock();
      final previous = log.changes.lastOrNull?.at;
      final boundary = previous != null && previous.isAfter(observed)
          ? previous
          : observed;
      final at = now.isAfter(boundary)
          ? now
          : boundary.add(const Duration(microseconds: 1));
      final RoomChange change = (
        id: key,
        replacement: info,
        devices: Set.unmodifiable(devices),
        at: at,
        observed: boundary,
      );
      final RoomLog data = (
        origin: log.origin,
        changes: [...log.changes, change],
      );
      final next = _replay(data);
      await store?.write(data);
      directory = next;
      log = data;
      recovered = false;
      return key;
    } finally {
      saving = false;
    }
  }
}
