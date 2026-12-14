import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/navigation/section_search.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/features/users/application/user_session.dart';
import 'package:roomsense/features/users/presentation/session_scope.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

import '../../signed_in_app.dart';

Future<void> launch(
  WidgetTester tester, {
  Size size = const Size(1200, 780),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(await signedInApp());
  await tester.pumpAndSettle();
}

void expectPage(WidgetTester tester, Section section) {
  final view = find.byType(SectionPlaceholder);
  expect(find.byWidget(section.page), findsOneWidget);
  if (section == Section.overview) {
    expect(view, findsNothing);
    expect(find.text('Room health'), findsOneWidget);
  } else if (section == Section.monitoring) {
    expect(view, findsNothing);
    expect(find.text('Recent readings'), findsOneWidget);
  } else if (section == Section.analytics) {
    expect(view, findsNothing);
    expect(find.text('Room comparison'), findsOneWidget);
  } else if (section == Section.rooms) {
    expect(view, findsNothing);
    expect(find.text('Add room'), findsOneWidget);
  } else if (section == Section.alerts) {
    expect(view, findsNothing);
    expect(find.text(section.title), findsOneWidget);
    expect(find.text('Notification settings'), findsOneWidget);
  } else if (section == Section.health) {
    expect(view, findsNothing);
    expect(find.text('Run diagnostics'), findsOneWidget);
    expect(find.text('Service alerts'), findsOneWidget);
  } else if (section == Section.users) {
    expect(view, findsNothing);
    expect(find.text('Add user'), findsOneWidget);
    expect(find.text('Audit history'), findsOneWidget);
  } else if (section == Section.settings) {
    expect(view, findsNothing);
    expect(find.text('Accessibility'), findsOneWidget);
  } else {
    expect(
      find.descendant(of: view, matching: find.text(section.title)),
      findsOneWidget,
    );
    expect(find.text('Coming soon'), findsOneWidget);
  }
  expect(tester.widget<Sidebar>(find.byType(Sidebar).first).current, section);
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
    'the macOS View menu reuses search and the same nine destinations',
    (tester) async {
      await launch(tester);
      final menuBar = tester.widget<PlatformMenuBar>(
        find.byType(PlatformMenuBar),
      );
      final view = menuBar.menus.whereType<PlatformMenu>().singleWhere(
        (menu) => menu.label == 'View',
      );
      final items = view.menus
          .whereType<PlatformMenuItemGroup>()
          .single
          .members;
      final search = view.menus.singleWhere(
        (item) => item.label == 'Search Sections…',
      );
      expect(
        search.shortcut,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true),
      );
      search.onSelected!();
      await tester.pumpAndSettle();
      expect(find.byType(SectionSearch), findsOneWidget);
      for (final section in Section.values) {
        items.singleWhere((item) => item.label == section.label).onSelected!();
        await tester.pumpAndSettle();
        expect(find.byType(SectionSearch), findsNothing);
        expectPage(tester, section);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('the sidebar uses the profile supplied by the app', (
    tester,
  ) async {
    await launch(tester);
    await tester.pumpWidget(await signedInApp(viewer: true));
    await tester.pumpAndSettle();
    expect(find.text('Sam Lee'), findsOneWidget);
    expect(find.text('SL'), findsOneWidget);
    expect(find.text('Viewer'), findsOneWidget);
    expect(find.text('Alex Morgan'), findsNothing);
  });

  testWidgets(
    'pages and dialogs share one session across navigation and theme changes',
    (tester) async {
      await launch(tester);
      UserSession sessionAt(Finder finder) =>
          SessionScope.of(tester.element(finder));
      final session = sessionAt(find.byWidget(Section.overview.page));
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(sessionAt(find.byType(SectionSearch)), same(session));
      await tester.tap(find.widgetWithText(ListTile, 'Rooms'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to dark mode'));
      await tester.pumpAndSettle();
      expect(sessionAt(find.byWidget(Section.rooms.page)), same(session));
      expect(find.text('Alex Morgan'), findsOneWidget);
    },
  );

  testWidgets('a 600-pixel-tall rail keeps the last destination visible', (
    tester,
  ) async {
    await launch(tester, size: const Size(840, 600));
    final settings = find.byTooltip('Settings').hitTestable();
    expect(settings, findsOneWidget);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expectPage(tester, Section.settings);
  });

  testWidgets(
    'the dashboard, live monitoring, analytics, rooms, alerts, health, users, settings and device inventory share the shell',
    (tester) async {
      await launch(tester);
      expectPage(tester, Section.overview);
      expect(Section.values, hasLength(9));
      for (final page in Section.values) {
        final item = find.descendant(
          of: find.byType(Sidebar),
          matching: find.text(page.label),
        );
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();
        expectPage(tester, page);
      }
    },
    variant: TargetPlatformVariant.desktop(),
  );

  for (final modifier in [
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
  ]) {
    testWidgets(
      'search with ${modifier.keyLabel}+K supports filtering and arrow navigation',
      (tester) async {
        await launch(tester);
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(modifier);
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        await tester.enterText(field, 'unknown');
        await tester.pumpAndSettle();
        expect(find.text('No matching sections'), findsOneWidget);
        await tester.enterText(field, 'management');
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(SectionSearch), findsNothing);
        expectPage(tester, Section.devices);
      },
    );
  }

  testWidgets('closing search and changing theme preserve the selected page', (
    tester,
  ) async {
    await launch(tester);
    await tester.tap(find.byTooltip('Open alerts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(SectionSearch), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SectionSearch), findsNothing);
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);
    expectPage(tester, Section.alerts);
  });

  testWidgets(
    'navigation stays usable when collapsed and resized to a drawer',
    (tester) async {
      await launch(tester);
      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Analytics'));
      await tester.pumpAndSettle();
      expectPage(tester, Section.analytics);

      for (final size in [
        const Size(820, 600),
        const Size(640, 450),
        const Size(360, 360),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.byTooltip('Open sidebar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Live monitoring'));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      tester.view.physicalSize = const Size(1200, 780);
      await tester.pumpAndSettle();
      expectPage(tester, Section.monitoring);
    },
  );

  testWidgets('profile menu links to user management', (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('Account menu'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(PopupMenuItem<Section>, 'Users & access'),
    );
    await tester.pumpAndSettle();
    expectPage(tester, Section.users);
  });

  testWidgets('search from the drawer can open a section by its full name', (
    tester,
  ) async {
    await launch(tester, size: const Size(720, 550));
    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  historical DATA ');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Analytics'));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    expectPage(tester, Section.analytics);
  });
}
