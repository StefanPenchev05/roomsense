import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/account.dart';

class LocalProfileStore implements ProfileStore {
  LocalProfileStore({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;

  Future<File> _file(String id) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError('Invalid account identifier');
    }
    return File('${(await directory()).path}/roomsense-profile-$id.json');
  }

  @override
  Future<ProfileRecord?> read(String accountId) async {
    final file = await _file(accountId);
    if (!await file.exists()) return null;
    if (await file.length() > 2000000) {
      throw const FormatException('Profile is too large');
    }
    final json = jsonDecode(await file.readAsString());
    if (json is! Map || json['version'] != 1 || json['id'] != accountId) {
      throw const FormatException('Invalid profile');
    }
    try {
      final PersonalInfo info = (
        first: json['first'] as String,
        last: json['last'] as String,
        username: json['username'] as String,
        email: json['email'] as String,
        bio: json['bio'] as String,
        photo: json['photo'] == null
            ? null
            : base64Decode(json['photo'] as String),
      );
      if (info.errors.isNotEmpty) {
        throw const FormatException('Invalid personal information');
      }
      final events = <Activity>[
        for (final item in json['activity'] as List)
          (
            event: ProfileEvent.values.byName(item['type'] as String),
            at: DateTime.parse(item['at'] as String).toUtc(),
          ),
      ];
      return ProfileRecord(info, events);
    } on TypeError {
      throw const FormatException('Invalid profile fields');
    } on ArgumentError {
      throw const FormatException('Unknown account event');
    }
  }

  @override
  Future<void> write(String accountId, ProfileRecord profile) async {
    final file = await _file(accountId);
    await file.parent.create(recursive: true);
    final data = profile.info;
    final encoded = jsonEncode({
      'version': 1,
      'id': accountId,
      'first': data.first,
      'last': data.last,
      'username': data.username,
      'email': data.email,
      'bio': data.bio,
      'photo': data.photo == null ? null : base64Encode(data.photo!),
      'activity': [
        for (final a in profile.activity)
          {'type': a.event.name, 'at': a.at.toUtc().toIso8601String()},
      ],
    });
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(file.path);
  }
}
