import '../domain/preferences.dart';

enum Notice {
  conditions('Environmental conditions', Pref.conditions),
  thresholds('Threshold violations', Pref.thresholds),
  devices('Device connectivity', Pref.devices),
  server('Server availability', Pref.server),
  health('System health', Pref.health);

  const Notice(this.label, this.option);
  final String label;
  final Setting<bool> option;
}

enum Delivery { disabled, quiet, filtered, inApp, desktop, desktopSound }

Delivery notificationDelivery(Preferences prefs, Notice kind, int severity) {
  if (!prefs.get(Pref.enabled)) return Delivery.disabled;
  if (prefs.get(Pref.quiet)) return Delivery.quiet;
  if ((kind == Notice.thresholds && !prefs.get(Pref.conditions)) ||
      !prefs.get(kind.option) ||
      severity < prefs.get(Pref.severity)) {
    return Delivery.filtered;
  }
  if (!prefs.get(Pref.desktop)) return Delivery.inApp;
  return prefs.get(Pref.sound) ? Delivery.desktopSound : Delivery.desktop;
}
