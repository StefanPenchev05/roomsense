import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Prototype-only local verifiers and a simulated session marker. Kept apart
/// from both the editable profiles and the application preferences.
class LocalAuthStore {
  LocalAuthStore({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;

  Future<File> _file() async =>
      File('${(await directory()).path}/roomsense-auth.json');

  Future<Map<String, dynamic>?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  }

  Future<void> write(Map<String, Object?> data) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final staging = File('${file.path}.tmp');
    await staging.writeAsString(jsonEncode(data), flush: true);
    await staging.rename(file.path);
  }
}
