import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/analytics/presentation/analytics_page.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_page.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/rooms/presentation/rooms_page.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder key(String name) => find.byKey(ValueKey(name));
Future<void> section(WidgetTester t, String name) => tap(
  t,
  find.descendant(of: find.byType(Sidebar), matching: find.text(name)),
);
Future<SettingsController> launch(WidgetTester t) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1450, 1024);
  addTearDown(t.view.reset);
  final settings = SettingsController();
  addTearDown(settings.dispose);
  await t.pumpWidget(RoomSenseApp.simulated(settings: settings));
  await t.pumpAndSettle();
  await section(t, 'Rooms');
  return settings;
}

BuildContext page(WidgetTester t) => t.element(find.byType(RoomsPage));
Snapshot current(WidgetTester t) =>
    OverviewScope.of(page(t)).controller.feed.snapshot!;
void main() {
  testWidgets(
    'a scrolled directory and the unassigned device list restore independent state',
    (t) async {
      await launch(t);
      t.view.physicalSize = const Size(860, 650);
      await t.pumpAndSettle();
      await tap(t, key('card-room-2'));
      await tap(t, find.byTooltip('Remove room'));
      await tap(t, find.text('Remove room'));
      expect(t.takeException(), isNull);
      await tap(t, find.text('Unassigned devices (2)'));
      expect(find.textContaining('RS-03'), findsOneWidget);
      await tap(t, key('card-room-5'));
      await tap(t, find.text('All rooms'));
      expect(t.takeException(), isNull);
      expect(find.textContaining('RS-03'), findsOneWidget);
    },
  );

  testWidgets(
    'empty and offline simulations protect stored rooms and allow recovery',
    (t) async {
      await launch(t);
      Future<void> mode(String label) async {
        await tap(t, find.byTooltip('Simulation scenarios'));
        await tap(t, find.text(label).last);
      }

      await mode('No devices');
      expect(current(t).inventory, isEmpty);
      await tap(t, find.text('Return to live simulation'));
      expect(current(t).inventory.length, 12);
      await mode('No rooms');
      expect(find.text('No rooms registered'), findsOneWidget);
      await tap(t, find.text('Add room'));
      await t.enterText(key('room-Room name'), 'New office');
      await tap(t, find.text('Create room'));
      expect(current(t).rooms.last.name, 'New office');
      await mode('Server offline');
      expect(current(t).online, isFalse);
      await tap(t, find.text('Retry'));
      expect(current(t).online, isTrue);
      await mode('Request error');
      expect(find.text('Couldn’t load rooms.'), findsOneWidget);
      await tap(t, find.text('Retry'));
      expect(current(t).rooms.last.name, 'New office');
    },
  );

  testWidgets('overview and live reading inspections open the matching room', (
    t,
  ) async {
    await launch(t);
    await section(t, 'Overview');
    await tap(t, find.text('High humidity'));
    await tap(
      t,
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Manage rooms'),
      ),
    );
    expect(RoomScope.of(page(t)).selected, 'room-3');
    await tap(t, find.text('Live monitoring').last);
    await tap(t, find.text('Lab 204').last);
    await tap(t, find.text('Room details'));
    expect(RoomScope.of(page(t)).selected, 'room-3');
  });

  testWidgets(
    'creation, editing, search, validation and unsaved change protection',
    (t) async {
      await launch(t);
      await tap(t, find.text('Add room'));
      await t.enterText(key('room-Room name'), 'Library');
      await t.pumpAndSettle();
      expect(find.text('This room name is already in use.'), findsOneWidget);
      await t.enterText(key('room-Room name'), 'Orchid');
      await t.enterText(key('room-Room code'), '311');
      await t.enterText(key('room-Location, floor or building'), 'West wing');
      await t.enterText(key('room-Description'), 'Plants and sensors');
      await tap(t, find.text('Create room'));
      expect(current(t).rooms, hasLength(7));
      expect(find.text('Plants and sensors'), findsOneWidget);
      expect(find.text('No devices assigned'), findsWidgets);
      await tap(t, find.text('Edit room'));
      await t.enterText(key('room-Room name'), 'Discard me');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await tap(t, find.text('Discard'));
      expect(current(t).rooms.last.name, 'Orchid');
      await tap(t, find.text('Edit room'));
      await t.enterText(key('room-Room name'), 'Greenhouse');
      await tap(t, find.text('Save changes'));
      await tap(t, find.text('All rooms'));
      await t.enterText(key('room-search'), 'west wing');
      await t.pumpAndSettle();
      expect(find.text('Greenhouse'), findsOneWidget);
      expect(find.text('Lab 204'), findsNothing);
      await tap(t, find.byTooltip('Clear search'));
      await tap(t, key('count-critical'));
      expect(find.text('Greenhouse'), findsNothing);
      expect(find.text('Conference A'), findsOneWidget);
    },
  );

  testWidgets(
    'reassign at creation, detach, reattach and remove with confirmation',
    (t) async {
      final settings = await launch(t);
      await tap(t, find.text('Add room'));
      await t.enterText(key('room-Room name'), 'North');
      await tap(t, find.text('Devices (0)'));
      await tap(t, key('assign-RS-01'));
      await tap(t, find.text('Create room'));
      expect(find.text('Move devices?'), findsOneWidget);
      await tap(t, find.text('Move devices'));
      expect(current(t).rooms.last.devices.single.id, 'RS-01');
      expect(current(t).rooms.first.devices.single.id, 'RS-02');
      await tap(t, find.text('Manage assignments'));
      await tap(t, key('assign-RS-01'));
      await tap(t, find.text('Save changes'));
      expect(current(t).unassigned.single.id, 'RS-01');
      await tap(t, find.text('Manage assignments'));
      await tap(t, find.text('Unassigned').first);
      await tap(t, key('assign-RS-01'));
      await tap(t, find.text('Save changes'));
      expect(current(t).unassigned, isEmpty);
      settings.set(Pref.room, current(t).rooms.last.id);
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Remove room'));
      await tap(t, find.text('Cancel'));
      expect(current(t).rooms.length, 7);
      await tap(t, find.byTooltip('Remove room'));
      await tap(t, find.text('Remove room'));
      expect(current(t).rooms.length, 6);
      expect(current(t).unassigned.single.id, 'RS-01');
      expect(settings.value.get(Pref.room), isEmpty);
      expect(current(t).archivedRooms.single.name, 'North');
    },
  );

  testWidgets(
    'custom Fahrenheit thresholds validate and reset without changing units',
    (t) async {
      final settings = await launch(t);
      settings
        ..set(Pref.temperature, '°F')
        ..set(Pref.decimals, 0);
      await t.pumpAndSettle();
      await tap(t, key('card-room-2'));
      await tap(t, find.text('Edit thresholds'));
      await tap(t, key('custom-temperature'));
      await t.enterText(key('temperature-2'), '99');
      await t.pumpAndSettle();
      expect(find.textContaining('Use increasing'), findsOneWidget);
      await t.enterText(key('temperature-2'), '68');
      await tap(t, find.text('Save changes'));
      final model = OverviewScope.of(page(t)).controller;
      final room = current(t).rooms[1];
      expect(room.bands(Metric.temperature).$3, 20);
      expect(model.report!.status(room), Condition.warning);
      await tap(t, find.text('Edit thresholds'));
      await tap(t, find.text('Restore defaults'));
      await tap(t, find.text('Save changes'));
      expect(
        current(t).rooms[1].bands(Metric.temperature),
        Metric.temperature.bands,
      );
      expect(settings.value.get(Pref.temperature), '°F');
    },
  );

  testWidgets(
    'the selected room opens its live feed, analytics and current comparison',
    (t) async {
      await launch(t);
      await tap(t, key('card-room-1'));
      await tap(t, find.text('Live monitoring').last);
      final live = MonitoringScope.of(t.element(find.byType(MonitoringPage)));
      expect(live.roomIds, {'room-1'});
      await section(t, 'Rooms');
      await tap(t, key('card-room-3'));
      await tap(t, find.text('Analytics').last);
      final history = AnalyticsScope.of(t.element(find.byType(AnalyticsPage)));
      expect(history.roomIds, {'room-3'});
      await section(t, 'Rooms');
      await tap(t, find.text('Compare rooms'));
      await tap(t, find.text('Compare history'));
      expect(history.roomIds.length, 6);
    },
  );

  testWidgets(
    'French, large type, narrow layout, dark theme and simulated outages',
    (t) async {
      final settings = await launch(t);
      settings
        ..set(Pref.theme, 'dark')
        ..set(Pref.language, 'fr')
        ..set(Pref.size, 130);
      t.view.physicalSize = const Size(680, 640);
      await t.pumpAndSettle();
      expect(find.text('Ajouter une salle'), findsOneWidget);
      await tap(t, key('card-room-1'));
      expect(RoomScope.of(page(t)).selected, 'room-1');
      await tap(t, find.text('Modifier la salle'));
      await tap(t, find.text('Seuils').last);
      await tap(t, key('custom-temperature'));
      await tap(t, find.text('Annuler'));
      await tap(t, find.text('Ignorer'));
      settings
        ..set(Pref.showCached, false)
        ..set(Pref.address, 'https://room.invalid/api');
      await t.pumpAndSettle();
      expect(find.textContaining('Connexion interrompue'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
