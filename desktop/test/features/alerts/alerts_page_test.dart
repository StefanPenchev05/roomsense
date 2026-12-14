import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/alerts/infrastructure/alert_store.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_controller.dart';
import 'package:roomsense/features/alerts/presentation/alerts_page.dart';
import 'package:roomsense/features/alerts/presentation/rule_editor.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/rooms/presentation/widgets/room_editor.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

import '../../signed_in_app.dart';

DesktopShellState shell(WidgetTester t) =>
    t.state<DesktopShellState>(find.byType(DesktopShell));
AlertScope scope(WidgetTester t) =>
    AlertScope.of(t.element(find.byType(AlertsPage)));
Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> tab(WidgetTester t, AlertTab tab) =>
    tap(t, find.byKey(ValueKey(tab)));
Future<void> section(WidgetTester t, Section s) async {
  shell(t).selectSection(s);
  await t.pumpAndSettle();
}

Future<SimulatedTelemetryRepository> launch(
  WidgetTester t, {
  SettingsController? settings,
  Scenario mode = Scenario.live,
  bool viewer = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1360, 940);
  addTearDown(t.view.reset);
  final app = await signedInApp(settings: settings, viewer: viewer);
  final source = app.overviewRepository as SimulatedTelemetryRepository;
  source.scenario = mode;
  await t.pumpWidget(app);
  if (mode == Scenario.slow) {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    shell(t).selectSection(Section.alerts);
    await t.pump();
  } else {
    await t.pumpAndSettle();
    await section(t, Section.alerts);
  }
  return source;
}

void main() {
  testWidgets(
    'restored sessions share incident history but keep read states and acknowledgements separate',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 900);
      addTearDown(t.view.reset);
      final store = MemoryAlertStore();
      Future<AlertController> restore(bool viewer) async {
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        final app = await signedInApp(viewer: viewer);
        await t.pumpWidget(
          RoomSenseApp(
            authentication: app.authentication,
            profileStore: app.profileStore,
            overviewRepository: app.overviewRepository,
            alertStore: store,
          ),
        );
        await t.pumpAndSettle();
        await section(t, Section.alerts);
        return scope(t).model;
      }

      final first = await restore(false);
      final id = first.book.active.first.id;
      await first.acknowledge([id]);
      await first.updateNotices(first.inbox, read: true);
      await first.setRules([
        ...first.book.rules,
        AlertRule(AlertType.failed, deviceId: 'RS-01', delay: 45),
      ]);
      final second = await restore(true);
      expect(second.unread, 3);
      expect(second.book.active, hasLength(3));
      expect(second.book.rules.last.delay, 45);
      expect(
        second.book.find(id)!.acknowledgements.containsKey(second.user),
        isFalse,
      );
      await second.updateNotices(second.inbox, remove: true);
      final back = await restore(false);
      expect(back.inbox, hasLength(3));
      expect(back.unread, 0);
      expect(
        back.book.find(id)!.acknowledgements[back.user]?.name,
        'Alex Morgan',
      );
    },
  );

  testWidgets(
    'bell, reading, removal and bulk acknowledgement are independent',
    (t) async {
      await launch(t);
      final model = scope(t).model;
      expect(model.unread, 3);
      await tap(t, find.byTooltip('Open alerts'));
      expect(find.text('Notification centre'), findsOneWidget);
      await tap(t, find.text('View alert').first);
      expect(find.text('Lifecycle'), findsOneWidget);
      expect(model.unread, 2);
      expect(
        model.book.active.where((r) => r.acknowledgements.isNotEmpty),
        hasLength(1),
      );
      await tap(t, find.byTooltip('Close details'));
      await tap(t, find.byTooltip('Mark as unread').first);
      expect(model.unread, 3);
      await tap(t, find.byTooltip('Mark as read').last);
      expect(model.unread, 2);
      await tap(t, find.text('Mark all as read'));
      expect(model.unread, 0);
      await tap(t, find.byTooltip('Remove notification').first);
      expect(model.inbox, hasLength(2));
      expect(model.book.active, hasLength(3));
      await tab(t, AlertTab.active);
      await tap(t, find.byType(Checkbox).first);
      await tap(t, find.text('Acknowledge (2)'));
      expect(model.book.active, hasLength(3));
      expect(
        model.book.active.every(
          (r) => r.acknowledgements[model.user]?.name == 'Alex Morgan',
        ),
        isTrue,
      );
      await section(t, Section.overview);
      expect(find.text('Unacknowledged'), findsNothing);
    },
  );

  testWidgets(
    'alert details retain evidence and link to live sensor, analytics and device',
    (t) async {
      await launch(t, viewer: true);
      final model = scope(t).model;
      expect(
        model.book.active.any(
          (r) => r.acknowledgements.containsKey(model.user),
        ),
        isFalse,
      );
      Future<void> open() async {
        await section(t, Section.alerts);
        await tap(t, find.text('High CO₂').first);
      }

      await open();
      expect(find.text('Original limit'), findsOneWidget);
      expect(find.text('Measurement history'), findsOneWidget);
      await tap(t, find.text('Acknowledge'));
      final r = model.book.active.singleWhere(
        (a) => a.origin.metric == Metric.co2,
      );
      expect(r.acknowledgements[model.user]?.name, 'Sam Lee');
      expect(model.unread, 3);
      await tap(t, find.text('Live readings'));
      final live = MonitoringScope.of(
        t.element(find.byWidget(Section.monitoring.page)),
      );
      expect(live.sensorId, r.origin.sensor);
      expect(live.deviceId, r.origin.deviceId);
      await tap(t, find.byTooltip('Related alerts'));
      expect(scope(t).request.sensor, r.origin.sensor);
      await open();
      await tap(t, find.text('View period'));
      final history = AnalyticsScope.of(
        t.element(find.byWidget(Section.analytics.page)),
      );
      expect(history.metric, Metric.co2);
      expect(history.roomIds, {r.origin.roomId});
      await tap(t, find.byTooltip('Alert history'));
      expect(scope(t).request.from, isNotNull);
      await open();
      await tap(t, find.text('Device details'));
      await tap(t, find.text('Device alerts'));
      expect(scope(t).request.device, 'RS-01');
    },
  );

  testWidgets(
    'filters, empty search and background resolution preserve the history',
    (t) async {
      final source = await launch(t);
      final model = scope(t).model;
      await t.enterText(find.byType(TextField), 'nowhere');
      await t.pumpAndSettle();
      expect(find.text('No matching alerts'), findsOneWidget);
      await tap(t, find.byTooltip('Clear search'));
      await tap(t, find.text('Studio'));
      expect(find.text('Device offline'), findsOneWidget);
      expect(find.text('High CO₂'), findsNothing);
      await tap(t, find.text('Clear filters'));
      expect(find.text('High CO₂'), findsOneWidget);
      await section(t, Section.rooms);
      source.scenario = Scenario.normal;
      await model.feed.refresh(reset: true);
      await section(t, Section.alerts);
      expect(find.text('No active alerts'), findsOneWidget);
      await tab(t, AlertTab.history);
      expect(find.text('High CO₂'), findsOneWidget);
      await tap(t, find.text('High CO₂'));
      expect(find.text('Recovered'), findsOneWidget);
    },
  );

  testWidgets(
    'rule validation, scope, edit, toggle, removal and shared thresholds',
    (t) async {
      final settings = SettingsController()..set(Pref.temperature, '°F');
      await launch(t, settings: settings);
      final model = scope(t).model;
      await tab(t, AlertTab.rules);
      expect(find.textContaining('°F'), findsWidgets);
      await tap(t, find.text('Create rule'));
      await tap(t, find.text('Save rule'));
      expect(find.text('Choose a room or device.'), findsOneWidget);
      await tap(t, find.text('All rooms'));
      await tap(t, find.text('Studio').last);
      final first = find
          .descendant(
            of: find.byType(RuleEditor),
            matching: find.byType(TextField),
          )
          .first;
      await t.enterText(first, '-3');
      await tap(t, find.text('Save rule'));
      expect(find.text('Enter whole seconds from 0 to 86400.'), findsOneWidget);
      await t.enterText(first, '12');
      await tap(t, find.text('Save rule'));
      expect(model.book.rules.last.delay, 12);
      await tap(t, find.byTooltip('Edit rule').first);
      await t.enterText(first, '33');
      await tap(t, find.text('Save rule'));
      expect(model.book.rules.last.delay, 33);
      await tap(t, find.byType(Switch).first);
      expect(model.book.rules.last.enabled, isFalse);
      await tap(t, find.byTooltip('Remove rule'));
      await tap(t, find.text('Remove'));
      expect(model.book.rules.any((r) => r.custom), isFalse);
      await tap(t, find.text('Edit thresholds'));
      expect(find.byType(RoomEditor), findsOneWidget);
      expect(t.widget<RoomEditor>(find.byType(RoomEditor)).initialTab, 2);
    },
  );

  testWidgets(
    'notification test and Do Not Disturb use the same persistent policy',
    (t) async {
      final settings = SettingsController();
      await launch(t, settings: settings);
      final model = scope(t).model;
      await tap(t, find.text('Notification settings'));
      await tap(t, find.text('Run test'));
      expect(model.inbox.first.event, NoticeEvent.test);
      final count = model.unread;
      settings.set(Pref.quiet, true);
      await t.pumpAndSettle();
      await tap(t, find.text('Run test'));
      expect(model.unread, count);
      await tap(t, find.byTooltip('Open alerts'));
      expect(find.text('Test notification'), findsOneWidget);
    },
  );

  testWidgets(
    'slow initial read uses one skeleton and refresh keeps rows and selection mounted',
    (t) async {
      await launch(t, mode: Scenario.slow);
      expect(find.byType(Skeleton), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      final model = scope(t).model;
      final first = t.element(find.byType(TextField));
      final pending = model.feed.refresh();
      await t.pump();
      expect(t.element(find.byType(TextField)), same(first));
      expect(find.text('High CO₂'), findsWidgets);
      expect(find.byType(Skeleton), findsNothing);
      await t.pump(const Duration(seconds: 3));
      await pending;
      await t.pumpAndSettle();
      expect(
        model.book.active.where((r) => r.origin.metric == Metric.co2),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'failed request becomes an infrastructure record, retry and recovery end loading',
    (t) async {
      final source = await launch(t, mode: Scenario.failure);
      final model = scope(t).model;
      expect(model.pending, isFalse);
      expect(model.book.active.single.origin.type, AlertType.sync);
      expect(find.byType(Skeleton), findsNothing);
      source.scenario = Scenario.normal;
      await tap(t, find.text('Retry'));
      expect(model.book.active, isEmpty);
      expect(model.book.records.first.reason, ResolutionReason.recovered);
    },
  );

  testWidgets(
    'compact French, reduced motion and dark mode support all tabs and dialogs',
    (t) async {
      final settings = SettingsController()
        ..set(Pref.size, 130)
        ..set(Pref.language, 'fr')
        ..set(Pref.reduceMotion, true)
        ..set(Pref.theme, 'dark');
      await launch(t, settings: settings);
      t.view.physicalSize = const Size(362, 700);
      await t.pumpAndSettle();
      final context = t.element(find.byType(AlertsPage));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(MediaQuery.disableAnimationsOf(context), isTrue);
      expect(find.text('Alertes et notifications'), findsOneWidget);
      await tap(t, find.text('Humidité élevée').first);
      expect(find.text('Cycle de vie'), findsOneWidget);
      await tap(t, find.byTooltip('Fermer les détails'));
      for (final item in AlertTab.values) {
        await tab(t, item);
        if (item == AlertTab.rules) {
          await tap(t, find.text('Créer une règle'));
          await tap(t, find.text('Annuler'));
        }
        expect(t.takeException(), isNull);
      }
      expect(find.text('Centre de notifications'), findsOneWidget);
    },
  );
}
