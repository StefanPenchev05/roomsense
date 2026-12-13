import 'package:roomsense/shared/presentation/strings.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'section.dart';

/// Register the shortcuts with AppKit as well as Flutter's focus system.
class MacOSMenu extends StatelessWidget {
  const MacOSMenu({
    super.key,
    required this.onSearch,
    required this.onProfile,
    required this.onSelect,
    required this.child,
  });

  final VoidCallback onSearch;
  final VoidCallback onProfile;
  final ValueChanged<Section> onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.macOS) return child;
    const keyboard = SelectionChangedCause.keyboard;
    return PlatformMenuBar(
      menus: [
        PlatformMenu(
          label: 'RoomSense',
          menus: [
            const PlatformProvidedMenuItem(type: .about),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: context.tr('My profile'),
                  onSelected: onProfile,
                ),
                PlatformMenuItem(
                  label: context.tr('Settings…'),
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.comma,
                    meta: true,
                  ),
                  onSelected: () => onSelect(Section.settings),
                ),
              ],
            ),
            const PlatformProvidedMenuItem(type: .servicesSubmenu),
            const PlatformMenuItemGroup(
              members: [
                PlatformProvidedMenuItem(type: .hide),
                PlatformProvidedMenuItem(type: .hideOtherApplications),
                PlatformProvidedMenuItem(type: .showAllApplications),
              ],
            ),
            const PlatformProvidedMenuItem(type: .quit),
          ],
        ),
        PlatformMenu(
          label: context.tr('Edit'),
          menus: [
            _edit(
              context.tr('Undo'),
              LogicalKeyboardKey.keyZ,
              const UndoTextIntent(keyboard),
            ),
            _edit(
              context.tr('Redo'),
              LogicalKeyboardKey.keyZ,
              const RedoTextIntent(keyboard),
              shift: true,
            ),
            PlatformMenuItemGroup(
              members: [
                _edit(
                  context.tr('Cut'),
                  LogicalKeyboardKey.keyX,
                  const CopySelectionTextIntent.cut(keyboard),
                ),
                _edit(
                  context.tr('Copy'),
                  LogicalKeyboardKey.keyC,
                  CopySelectionTextIntent.copy,
                ),
                _edit(
                  context.tr('Paste'),
                  LogicalKeyboardKey.keyV,
                  const PasteTextIntent(keyboard),
                ),
                _edit(
                  context.tr('Select All'),
                  LogicalKeyboardKey.keyA,
                  const SelectAllTextIntent(keyboard),
                ),
              ],
            ),
          ],
        ),
        PlatformMenu(
          label: context.tr('View'),
          menus: [
            PlatformMenuItem(
              label: context.tr('Search Sections…'),
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyK,
                meta: true,
              ),
              onSelected: onSearch,
            ),
            PlatformMenuItemGroup(
              members: [
                for (final section in Section.values)
                  PlatformMenuItem(
                    label: context.tr(section.label),
                    onSelected: () => onSelect(section),
                  ),
              ],
            ),
            const PlatformProvidedMenuItem(type: .toggleFullScreen),
          ],
        ),
        PlatformMenu(
          label: context.tr('Window'),
          menus: [
            PlatformProvidedMenuItem(type: .minimizeWindow),
            PlatformProvidedMenuItem(type: .zoomWindow),
            PlatformProvidedMenuItem(type: .arrangeWindowsInFront),
          ],
        ),
      ],
      child: child,
    );
  }

  PlatformMenuItem _edit(
    String label,
    LogicalKeyboardKey key,
    Intent intent, {
    bool shift = false,
  }) {
    return PlatformMenuItem(
      label: label,
      shortcut: SingleActivator(key, meta: true, shift: shift),
      onSelectedIntent: intent,
    );
  }
}
