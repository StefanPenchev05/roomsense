import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/priorities.dart';
import '../domain/teaching_profile.dart';

class MemoryTeachingStore implements TeachingStore {
  final _saved = <String, TeachingBook>{};
  @override
  Future<TeachingBook?> read(String account) async => _saved[account];
  @override
  Future<void> write(
    TeachingBook data, {
    required void Function() checkAccess,
  }) async {
    checkAccess();
    _saved[data.owner] = data;
  }
}

class LocalTeachingStore implements TeachingStore {
  LocalTeachingStore({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;
  Future<File> _file(String account) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(account)) {
      throw ArgumentError('Invalid account identifier');
    }
    return File('${(await directory()).path}/roomsense-teaching-$account.json');
  }

  @override
  Future<TeachingBook?> read(String account) async {
    final file = await _file(account);
    if (!await file.exists()) return null;
    final data = jsonDecode(await file.readAsString());
    if (data is! Map || data['version'] != 1 || data['owner'] != account) {
      throw const FormatException('Invalid teaching profile file');
    }
    try {
      final result = TeachingBook(
        account,
        activeId: data['active'],
        defaultId: data['default'],
        nextId: data['next'],
        profiles: [
          for (final row in data['profiles'] as List)
            TeachingProfileCodec.decode(row as Map),
        ],
      );
      if (!result.valid) {
        throw const FormatException('Invalid teaching profiles');
      }
      return result;
    } on TypeError {
      throw const FormatException('Invalid teaching profile fields');
    } on ArgumentError {
      throw const FormatException('Unknown teaching profile value');
    }
  }

  @override
  Future<void> write(
    TeachingBook data, {
    required void Function() checkAccess,
  }) async {
    if (!data.valid) throw const FormatException('Invalid teaching profiles');
    final file = await _file(data.owner);
    await file.parent.create(recursive: true);
    final content = jsonEncode({
      'version': 1,
      'owner': data.owner,
      'active': data.activeId,
      'default': data.defaultId,
      'next': data.nextId,
      'profiles': [
        for (final p in data.profiles) TeachingProfileCodec.encode(p),
      ],
    });
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temp.writeAsString(content, flush: true);
      checkAccess();
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}

abstract final class TeachingProfileCodec {
  static TeachingProfile decode(Map row) {
    final values = row['targets'] as Map;
    final comparisons = row['comparisons'] as Map;
    return TeachingProfile(
      id: row['id'],
      name: row['name'],
      description: row['description'],
      targets: {for (final t in Target.values) t: values[t.name] as num},
      flexibility: Flexibility.values.byName(row['flexibility']),
      locations: row['locations'],
      requiredFacilities: {
        for (final key in row['required'] as List) Facility.values.byName(key),
      },
      preferredFacilities: {
        for (final key in row['preferred'] as List) Facility.values.byName(key),
      },
      accessibility: {
        for (final key in row['accessibility'] as List)
          Accessibility.values.byName(key),
      },
      startsAt: row['start'] == null ? null : DateTime.parse(row['start']),
      setupMinutes: row['setup'],
      requireAvailability: row.containsKey('requireAvailability')
          ? row['requireAvailability'] as bool
          : true,
      priorities: Priorities({
        for (final pair in Comparison.values)
          pair: comparisons[pair.name] as int,
      }),
    );
  }

  static Map<String, dynamic> encode(TeachingProfile p) => {
    'id': p.id,
    'name': p.name,
    'description': p.description,
    'targets': {for (final t in Target.values) t.name: p.targets[t]},
    'flexibility': p.flexibility.name,
    'locations': p.locations,
    'required': p.requiredFacilities.map((f) => f.name).toList(),
    'preferred': p.preferredFacilities.map((f) => f.name).toList(),
    'accessibility': p.accessibility.map((f) => f.name).toList(),
    'start': p.startsAt?.toIso8601String(),
    'setup': p.setupMinutes,
    'requireAvailability': p.requireAvailability,
    'comparisons': {
      for (final e in p.priorities.choices.entries) e.key.name: e.value,
    },
  };
}
