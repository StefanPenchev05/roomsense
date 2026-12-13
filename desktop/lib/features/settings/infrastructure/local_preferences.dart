import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/preferences.dart';

class LocalPreferences implements PreferencesStore {
  LocalPreferences({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;
  Future<File> _file() async {
    final folder = await directory();
    return File('${folder.path}/roomsense-preferences.json');
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    final data = jsonDecode(await file.readAsString());
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid settings');
    }
    return data;
  }

  @override
  Future<void> write(Map<String, Object> values) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final staging = File('${file.path}.tmp');
    await staging.writeAsString(jsonEncode(values), flush: true);
    await staging.rename(file.path);
  }
}
