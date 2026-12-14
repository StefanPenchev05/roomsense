import 'package:roomsense/features/devices/domain/device_spec.dart';

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/room_directory.dart';

class LocalRoomStore implements RoomStore {
  LocalRoomStore({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;
  Future<File> _file() async =>
      File('${(await directory()).path}/roomsense-rooms.json');

  @override
  Future<RoomLog?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    final json = jsonDecode(await file.readAsString());
    if (json is! Map || ![1, 2].contains(json['version'])) {
      throw const FormatException('Unknown room file');
    }
    DateTime date(dynamic value) => DateTime.parse(value as String).toLocal();
    try {
      final changes = (json['changes'] as List).cast<Map>();
      if (changes.any(
        (e) =>
            !e.containsKey('room') &&
            (json['version'] == 1 || !e.containsKey('active')),
      )) {
        throw const FormatException('Missing room data');
      }
      return (
        origin: date(json['origin']),
        changes: [
          for (final e in changes)
            if (e.containsKey('active'))
              DeviceChange(
                id: e['id'],
                at: date(e['at']),
                observed: date(e['observed']),
                active: e['active'],
                room: e['assignment'] as String?,
                registration: e['name'] == null
                    ? null
                    : DeviceSpec(e['name'], {
                        for (final metric in e['metrics'] as List)
                          Metric.values.byName(metric),
                      }),
              )
            else
              RoomChange(
                id: e['id'] as String,
                at: date(e['at']),
                observed: date(e['observed']),
                devices: (e['devices'] as List).cast<String>().toSet(),
                replacement: e['room'] == null ? null : _room(e['room'] as Map),
              ),
        ],
      );
    } on TypeError {
      throw const FormatException('Invalid room record');
    } on ArgumentError {
      throw const FormatException('Unknown category or metric');
    }
  }

  RoomInfo _room(Map data) {
    final limits = <Metric, Bands>{};
    for (final e in (data['limits'] as Map).entries) {
      final v = (e.value as List).cast<num>();
      if (v.length != 4) throw const FormatException('Invalid limits');
      limits[Metric.values.byName(e.key as String)] = (
        v[0].toDouble(),
        v[1].toDouble(),
        v[2].toDouble(),
        v[3].toDouble(),
      );
    }
    return RoomInfo(
      data['name'] as String,
      RoomKind.values.byName(data['kind'] as String),
      description: data['description'] as String,
      location: data['location'] as String,
      code: data['code'] as String,
      overrides: limits,
    );
  }

  @override
  Future<void> write(RoomLog data) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final staging = File('${file.path}.tmp');
    final json = jsonEncode({
      'version': 2,
      'origin': data.origin.toUtc().toIso8601String(),
      'changes': [
        for (final change in data.changes)
          {
            'id': change.id,
            if (change is RoomChange) ...{
              'devices': change.devices.toList(),
              'room': _encode(change.replacement),
            } else if (change is DeviceChange) ...{
              'active': change.active,
              'assignment': change.room,
              if (change.registration case final spec?) ...{
                'name': spec.name,
                'metrics': [for (final m in spec.metrics) m.name],
              },
            },
            'observed': change.observed.toUtc().toIso8601String(),
            'at': change.at.toUtc().toIso8601String(),
          },
      ],
    });
    await staging.writeAsString(json, flush: true);
    await staging.rename(file.path);
  }

  Map? _encode(RoomInfo? info) => info == null
      ? null
      : {
          'name': info.name,
          'kind': info.kind.name,
          'description': info.description,
          'location': info.location,
          'code': info.code,
          'limits': {
            for (final MapEntry(key: m, value: (a, b, c, d))
                in info.overrides.entries)
              m.name: [a, b, c, d],
          },
        };
}
