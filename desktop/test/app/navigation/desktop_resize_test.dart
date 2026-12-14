import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/navigation/toolbar.dart';
import 'package:roomsense/features/users/presentation/profile_page.dart';

import '../../signed_in_app.dart';

void main() {
  for (final section in <Section?>[
    Section.overview,
    Section.monitoring,
    Section.analytics,
    Section.teaching,
    Section.recommendations,
    Section.rooms,
    Section.devices,
    Section.alerts,
    Section.health,
    Section.users,
    Section.settings,
    null, // Profile is opened from the account menu.
  ]) {
    testWidgets(
      '${section?.label ?? 'Profile'} fills the window across resizes and scale changes',
      (tester) async {
        final view = tester.view;
        addTearDown(view.reset);
        view.devicePixelRatio = 1;
        view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(await signedInApp());
        await tester.pumpAndSettle();

        final sidebar = find.byType(Sidebar);
        if (section == null) {
          await tester.tap(find.byTooltip('Account menu'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('My profile').last);
        } else if (section != Section.overview) {
          await tester.tap(
            find.descendant(of: sidebar, matching: find.text(section.label)),
          );
        }
        await tester.pumpAndSettle();

        final page = section == null
            ? find.byType(ProfilePage)
            : find.byWidget(section.page);
        final background = find
            .descendant(of: page, matching: find.byType(Material))
            .first;
        final original = tester.element(page);
        // Keep one live widget tree through a Retina → external display
        // move, fullscreen, Split View, then changes in display scaling.
        for (final (pixels, scale) in const [
          (Size(1280, 800), 1.0),
          (Size(1280, 800), 2.0),
          (Size(1440, 900), 1.0),
          (Size(2560, 1600), 2.0),
          (Size(3456, 2104), 2.0),
          (Size(3840, 2036), 2.0),
          (Size(1920, 1018), 1.0),
          (Size(1920, 1080), 1.0),
          (Size(954, 1080), 1.0),
          (Size(1920, 1080), 1.0),
          (Size(2560, 1440), 1.0),
          (Size(3440, 1440), 1.0),
          (Size(3440, 1440), 1.5),
          (Size(3840, 2160), 1.0),
          (Size(3840, 2160), 1.25),
          (Size(3840, 2160), 1.5),
          (Size(3840, 2160), 2.0),
          (Size(1280, 800), 1.0),
        ]) {
          view.physicalSize = pixels;
          view.devicePixelRatio = scale;
          await tester.pump();
          final size = pixels / scale;
          final reason = '$pixels at ${scale}x';
          final side = tester.getRect(sidebar);
          final bar = tester.getRect(find.byType(WorkspaceToolbar));
          expect(side.topLeft, Offset.zero, reason: reason);
          expect(
            side.width,
            size.width < 880 ? 72 : Sidebar.width,
            reason: reason,
          );
          expect(side.bottom, size.height, reason: reason);
          expect(bar.topLeft, side.topRight, reason: reason);
          expect(bar.right, size.width, reason: reason);
          final workspace = Rect.fromPoints(
            bar.bottomLeft,
            size.bottomRight(Offset.zero),
          );
          expect(tester.element(page), same(original), reason: reason);
          expect(tester.getRect(page), workspace, reason: reason);
          expect(tester.getRect(background), workspace, reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
        }
      },
      variant: TargetPlatformVariant.desktop(),
    );
  }
}
