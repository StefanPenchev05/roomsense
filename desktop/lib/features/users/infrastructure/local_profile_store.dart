import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  Uint8List? _readPhoto(String? encoded) {
    if (encoded == null) return null;
    final bytes = base64Decode(encoded);
    final header = ByteData.sublistView(bytes);
    if (bytes.length < 24 ||
        header.getUint32(0) != 0x89504e47 ||
        header.getUint32(16) > 512 ||
        header.getUint32(20) > 512) {
      throw const FormatException('Invalid profile picture');
    }
    return bytes;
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
        photo: _readPhoto(json['photo'] as String?),
      );
      if (info.errors.isNotEmpty) {
        throw const FormatException('Invalid personal information');
      }
      final history = json['activity'] as List;
      if (history.length > 33 || history.any((item) => item is! Map)) {
        throw const FormatException('Invalid account history');
      }
      final events = <Activity>[
        for (final item in history)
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

class MemoryProfileStore implements ProfileStore {
  final _profiles = <String, ProfileRecord>{};

  @override
  Future<ProfileRecord?> read(String accountId) async => _profiles[accountId];

  @override
  Future<void> write(String accountId, ProfileRecord profile) async {
    _profiles[accountId] = profile;
  }
}
