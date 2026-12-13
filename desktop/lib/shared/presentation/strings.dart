import 'package:flutter/widgets.dart';

extension LocalText on BuildContext {
  String tr(String key, [Map<String,Object> args = const {}]) {
    var value = Localizations.localeOf(this).languageCode == 'fr' ? _fr[key] ?? key : key;
    for (final entry in args.entries) {
      value = value.replaceAll('{${entry.key}}',entry.value.toString());
    }
    return value;
  }
}
const _fr = <String,String>{};
