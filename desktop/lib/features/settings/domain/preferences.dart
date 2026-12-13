enum SettingsGroup {
  appearance('Appearance'),
  measurements('Measurements'),
  region('Language & region'),
  monitoring('Monitoring'),
  notifications('Notifications'),
  connection('Connection'),
  storage('Data & storage'),
  account('Account'),
  about('About');

  const SettingsGroup(this.label);
  final String label;
}

/// Each key owns its persistent name, category, default and valid values.
/// JSON only contains primitives. Unknown or invalid fields cannot poison a session.
class Setting<T extends Object> {
  const Setting(
    this.id,
    this.group,
    this.initial, {
    this.choices,
    this.validate,
  });
  final String id;
  final SettingsGroup group;
  final T initial;
  final List<T>? choices;
  final bool Function(T)? validate;
  bool accepts(Object? value) =>
      value is T &&
      (choices?.contains(value) ?? true) &&
      (validate?.call(value) ?? true);
}

bool validAddress(String address) {
  final uri = Uri.tryParse(address);
  final hostPart = RegExp(
    r'^https?://([^/?#]+)',
    caseSensitive: false,
  ).firstMatch(address)?.group(1);
  return address.length <= 256 &&
      !RegExp(r'[\s\\]').hasMatch(address) &&
      uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty &&
      !uri.host.contains('%') &&
      !uri.host.startsWith('.') &&
      !uri.host.contains('..') &&
      hostPart != null &&
      !hostPart.endsWith(':') &&
      !hostPart.contains('@') &&
      !uri.hasQuery &&
      !uri.hasFragment &&
      uri.port > 0 &&
      uri.port <= 65535;
}

bool _validName(String name) =>
    name.isEmpty ||
    (name.trim() == name &&
        name.length <= 48 &&
        !RegExp(r'[\x00-\x1F]').hasMatch(name));
bool _validRoom(String id) =>
    id.isEmpty || RegExp(r'^[a-zA-Z0-9._-]{1,80}$').hasMatch(id);

abstract final class Pref {
  static const theme = Setting(
    'theme',
    SettingsGroup.appearance,
    'system',
    choices: ['system', 'light', 'dark'],
  );
  static const size = Setting(
    'size',
    SettingsGroup.appearance,
    100,
    choices: [90, 100, 115, 130],
  );
  static const reduceMotion = Setting(
    'reduceMotion',
    SettingsGroup.appearance,
    false,
  );
  static const temperature = Setting(
    'temperature',
    SettingsGroup.measurements,
    '°C',
    choices: ['°C', '°F'],
  );
  static const pressure = Setting(
    'pressure',
    SettingsGroup.measurements,
    'hPa',
    choices: ['hPa', 'kPa', 'inHg', 'mmHg'],
  );
  static const decimals = Setting(
    'decimals',
    SettingsGroup.measurements,
    -1,
    choices: [-1, 0, 1, 2],
  );
  static const language = Setting(
    'language',
    SettingsGroup.region,
    'system',
    choices: ['system', 'en', 'fr'],
  );
  static const date = Setting(
    'date',
    SettingsGroup.region,
    'system',
    choices: ['system', 'dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd'],
  );
  static const time = Setting(
    'time',
    SettingsGroup.region,
    'system',
    choices: ['system', '12', '24'],
  );
  static const zone = Setting(
    'zone',
    SettingsGroup.region,
    'system',
    choices: [
      'system',
      'UTC',
      'Europe/Luxembourg',
      'Europe/London',
      'Europe/Sofia',
      'America/New_York',
      'America/Los_Angeles',
      'Asia/Kolkata',
      'Asia/Tokyo',
      'Australia/Sydney',
    ],
  );
  static const automatic = Setting('automatic', SettingsGroup.monitoring, true);
  static const refresh = Setting(
    'refresh',
    SettingsGroup.monitoring,
    30,
    choices: [5, 10, 15, 30, 60],
  );
  static const liveRefresh = Setting(
    'liveRefresh',
    SettingsGroup.monitoring,
    5,
    choices: [5, 10, 15, 30],
  );
  static const livePeriod = Setting(
    'livePeriod',
    SettingsGroup.monitoring,
    15,
    choices: [5, 15, 30, 60],
  );
  static const overviewPeriod = Setting(
    'overviewPeriod',
    SettingsGroup.monitoring,
    'sixHours',
    choices: ['hour', 'sixHours', 'day', 'week'],
  );
  static const historyPeriod = Setting(
    'historyPeriod',
    SettingsGroup.monitoring,
    'day',
    choices: ['hour', 'sixHours', 'day', 'week'],
  );
  static const room = Setting(
    'room',
    SettingsGroup.monitoring,
    '',
    validate: _validRoom,
  );
  static const metric = Setting(
    'metric',
    SettingsGroup.monitoring,
    'temperature',
    choices: ['temperature', 'humidity', 'co2', 'noise'],
  );
  static const liveMetric = Setting(
    'liveMetric',
    SettingsGroup.monitoring,
    'all',
    choices: ['all', 'temperature', 'humidity', 'co2', 'noise'],
  );
  static const showCached = Setting(
    'showCached',
    SettingsGroup.monitoring,
    true,
  );
  static const enabled = Setting('enabled', SettingsGroup.notifications, true);
  static const conditions = Setting(
    'conditions',
    SettingsGroup.notifications,
    true,
  );
  static const thresholds = Setting(
    'thresholds',
    SettingsGroup.notifications,
    true,
  );
  static const devices = Setting('devices', SettingsGroup.notifications, true);
  static const server = Setting('server', SettingsGroup.notifications, true);
  static const health = Setting('health', SettingsGroup.notifications, true);
  static const severity = Setting(
    'severity',
    SettingsGroup.notifications,
    1,
    choices: [0, 1, 2],
  );
  static const desktop = Setting('desktop', SettingsGroup.notifications, true);
  static const sound = Setting('sound', SettingsGroup.notifications, false);
  static const quiet = Setting('quiet', SettingsGroup.notifications, false);
  static const address = Setting(
    'address',
    SettingsGroup.connection,
    'http://roomsense.local:8080/api/v1',
    validate: validAddress,
  );
  static const timeout = Setting(
    'timeout',
    SettingsGroup.connection,
    10,
    choices: [1, 5, 10, 15, 30, 60],
  );
  static const reconnect = Setting('reconnect', SettingsGroup.connection, true);
  static const delimiter = Setting(
    'delimiter',
    SettingsGroup.storage,
    ',',
    choices: [',', ';', '\t'],
  );
  static const csvHeader = Setting('csvHeader', SettingsGroup.storage, true);
  static const csvGaps = Setting('csvGaps', SettingsGroup.storage, true);
  static const csvDisplay = Setting('csvDisplay', SettingsGroup.storage, false);
  static const csvRegional = Setting(
    'csvRegional',
    SettingsGroup.storage,
    false,
  );
  static const exportName = Setting(
    'exportName',
    SettingsGroup.storage,
    'dated',
    choices: ['dated', 'metric'],
  );
  static const name = Setting(
    'name',
    SettingsGroup.account,
    '',
    validate: _validName,
  );
  static const all = <Setting<Object>>[
    theme,
    size,
    reduceMotion,
    temperature,
    pressure,
    decimals,
    language,
    date,
    time,
    zone,
    automatic,
    refresh,
    liveRefresh,
    livePeriod,
    overviewPeriod,
    historyPeriod,
    room,
    metric,
    liveMetric,
    showCached,
    enabled,
    conditions,
    thresholds,
    devices,
    server,
    health,
    severity,
    desktop,
    sound,
    quiet,
    address,
    timeout,
    reconnect,
    delimiter,
    csvHeader,
    csvGaps,
    csvDisplay,
    csvRegional,
    exportName,
    name,
  ];
}

class Preferences {
  const Preferences() : _values = const {};
  const Preferences._(this._values);
  final Map<String, Object> _values;
  T get<T extends Object>(Setting<T> key) =>
      (_values[key.id] ?? key.initial) as T;
  Preferences withValue<T extends Object>(Setting<T> key, T value) {
    if (!key.accepts(value)) throw ArgumentError.value(value, key.id);
    return Preferences._({..._values, key.id: value});
  }

  Preferences reset([SettingsGroup? category]) => category == null
      ? const Preferences()
      : Preferences._(
          {..._values}..removeWhere(
            (id, _) => Pref.all.any((k) => k.id == id && k.group == category),
          ),
        );
  Map<String, Object> toJson() => {'version': 1, ..._values};

  static ({Preferences value, bool repaired}) decode(
    Map<String, dynamic> json,
  ) {
    if (json['version'] != 1) {
      throw const FormatException('Unknown settings version');
    }
    final fields = <String, Object>{};
    var repaired = false;
    for (final option in Pref.all) {
      if (!json.containsKey(option.id)) continue;
      final value = json[option.id];
      if (option.accepts(value)) {
        fields[option.id] = value;
      } else {
        repaired = true;
      }
    }
    return (value: Preferences._(fields), repaired: repaired);
  }
}

abstract interface class PreferencesStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, Object> values);
}
