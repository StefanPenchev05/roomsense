import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

import '../../../signed_in_app.dart';

void main() {
  late SettingsController settings;
  late DesktopShellState shell;
  Future<void> start(WidgetTester t, {bool viewer = false}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1440, 900);
    addTearDown(t.view.reset);
    settings = SettingsController()..set(Pref.automatic, false);
    addTearDown(settings.dispose);
    await t.pumpWidget(await signedInApp(settings: settings, viewer: viewer));
    await t.pumpAndSettle();
    shell = t.state(find.byType(DesktopShell));
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> open(WidgetTester t, Section section) async {
    shell.selectSection(section);
    await t.pumpAndSettle();
  }

  testWidgets('empty previews hide editing until an administrator resumes', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1440, 900);
    addTearDown(t.view.reset);
    final repo = SimulatedTelemetryRepository()..scenario = Scenario.noDevices;
    for (final account in [operatorEmail, demoEmails.first]) {
      final auth = SimulatedAuthentication(iterations: 2);
      await auth.signIn(account, demoPassword, remember: true);
      await t.pumpWidget(
        RoomSenseApp(
          authentication: auth,
          profileStore: auth.profiles,
          overviewRepository: repo,
        ),
      );
      await t.pumpAndSettle();
      shell = t.state(find.byType(DesktopShell));
      await open(t, Section.devices);
      expect(find.text('No registered devices'), findsOneWidget);
      final resume = find.text('Return to live simulation');
      if (account == operatorEmail) {
        expect(find.text('Register device'), findsNothing);
        expect(resume, findsNothing);
      } else {
        await tap(t, resume);
        expect(find.text('Register device'), findsOneWidget);
        expect(key('device-RS-01'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    }
  });

  testWidgets(
    'room to device to live chart and history, then move and deactivate',
    (t) async {
      await start(t);
      await open(t, Section.rooms);
      await tap(t, find.text('Add room'));
      await t.enterText(key('room-Room name'), 'New lab');
      await tap(t, find.text('Create room'));
      await open(t, Section.devices);
      await tap(t, find.text('Register device'));
      await tap(t, find.text('Register'));
      expect(
        find.text('Enter a device name of up to 48 characters.'),
        findsOneWidget,
      );
      await t.enterText(key('device-name'), 'Lab climate');
      await tap(t, find.text('Unassigned').last);
      await tap(t, find.text('New lab').last);
      await tap(t, find.text('Register'));
      final tile = key('device-RS-13');
      expect(
        find.bySemanticsLabel('Deactivate device · RS-13'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Device details · RS-13'), findsOneWidget);
      expect(
        find.descendant(of: tile, matching: find.text('New lab')),
        findsOneWidget,
      );
      await tap(t, find.textContaining('RS-13 · Lab climate').first);
      await tap(t, find.text('Live readings'));
      final live = MonitoringScope.of(
        t.element(find.byWidget(Section.monitoring.page)),
      );
      expect(live.deviceId, 'RS-13');
      expect(live.roomIds, {'room-7'});
      expect(
        live.report!.groups.keys,
        containsAll([Metric.temperature, Metric.humidity]),
      );
      expect(find.bySemanticsLabel('Explore Humidity history'), findsOneWidget);
      await tap(t, find.byTooltip('Explore Humidity history'));
      final analytics = AnalyticsScope.of(
        t.element(find.byWidget(Section.analytics.page)),
      );
      expect(analytics.metric, Metric.humidity);
      expect(analytics.roomIds, {'room-7'});
      expect(analytics.report!.traces.single.sensor!.device.id, 'RS-13');
      expect(find.text('Export CSV'), findsOneWidget);
      await tap(t, find.byTooltip('Live readings'));
      expect(live.metrics, {Metric.humidity});
      await open(t, Section.devices);
      await tap(t, key('assign-RS-13'));
      await tap(t, find.widgetWithText(MenuItemButton, 'Library'));
      await tap(t, find.widgetWithText(FilledButton, 'Change room'));
      expect(
        find.descendant(of: tile, matching: find.text('Library')),
        findsOneWidget,
      );
      await tap(t, key('power-RS-13'));
      await tap(t, find.text('Cancel'));
      expect(key('assign-RS-13'), findsOneWidget);
      await tap(t, key('power-RS-13'));
      await tap(t, find.widgetWithText(FilledButton, 'Deactivate'));
      expect(key('assign-RS-13'), findsNothing);
      expect(find.text('Inactive'), findsOneWidget);
      final feed = OverviewScope.of(t.element(tile)).controller.feed;
      expect(feed.snapshot!.inactive.single.id, 'RS-13');
      await tap(t, key('power-RS-13'));
      await tap(t, find.widgetWithText(FilledButton, 'Reactivate'));
      expect(feed.snapshot!.unassigned.single.id, 'RS-13');
    },
  );
  testWidgets('room browser restores search after investigating a room', (
    t,
  ) async {
    await start(t);
    await open(t, Section.rooms);
    await t.enterText(key('room-search'), 'Lab');
    await t.pumpAndSettle();
    await tap(t, key('card-room-3'));
    await tap(t, find.text('All rooms'));
    expect(t.widget<TextField>(key('room-search')).controller!.text, 'Lab');
    expect(key('card-room-1'), findsNothing);
  });
  testWidgets(
    'viewer device inspection is read only and works in compact French at 130 percent',
    (t) async {
      await start(t, viewer: true);
      settings
        ..set(Pref.language, 'fr')
        ..set(Pref.theme, 'dark')
        ..set(Pref.size, 130)
        ..set(Pref.reduceMotion, true);
      t.view.physicalSize = const Size(380, 740);
      await open(t, Section.devices);
      expect(find.text('Enregistrer un appareil'), findsNothing);
      expect(key('assign-RS-01'), findsNothing);
      expect(key('power-RS-01'), findsNothing);
      await t.enterText(find.byType(TextField), 'RS-01');
      await t.pumpAndSettle();
      await tap(t, find.textContaining('RS-01 ·').first);
      expect(find.text('Détails de l’appareil'), findsOneWidget);
      await tap(t, find.text('Mesures en direct'));
      expect(find.byWidget(Section.monitoring.page), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'compact French registration and keyboard cancellation preserve the inventory',
    (t) async {
      await start(t);
      settings
        ..set(Pref.language, 'fr')
        ..set(Pref.theme, 'dark')
        ..set(Pref.size, 130)
        ..set(Pref.reduceMotion, true);
      t.view.physicalSize = const Size(380, 740);
      await open(t, Section.devices);
      await tap(t, find.text('Enregistrer un appareil'));
      await t.enterText(key('device-name'), 'Capteur mobile');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(key('device-name'), findsNothing);
      expect(key('device-RS-13'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
