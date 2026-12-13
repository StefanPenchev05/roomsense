import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'section.dart';

/// Register the shortcuts with AppKit as well as Flutter's focus system.
class MacOSMenu extends StatelessWidget {
  const MacOSMenu({
    super.key,
    required this.onSearch,
    required this.onSelect,
    required this.child,
  });

  final VoidCallback onSearch;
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
                  label: 'Settings…',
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
          label: 'Edit',
          menus: [
            _edit(
              'Undo',
              LogicalKeyboardKey.keyZ,
              const UndoTextIntent(keyboard),
            ),
            _edit(
              'Redo',
              LogicalKeyboardKey.keyZ,
              const RedoTextIntent(keyboard),
              shift: true,
            ),
            PlatformMenuItemGroup(
              members: [
                _edit(
                  'Cut',
                  LogicalKeyboardKey.keyX,
                  const CopySelectionTextIntent.cut(keyboard),
                ),
                _edit(
                  'Copy',
                  LogicalKeyboardKey.keyC,
                  CopySelectionTextIntent.copy,
                ),
                _edit(
                  'Paste',
                  LogicalKeyboardKey.keyV,
                  const PasteTextIntent(keyboard),
                ),
                _edit(
                  'Select All',
                  LogicalKeyboardKey.keyA,
                  const SelectAllTextIntent(keyboard),
                ),
              ],
            ),
          ],
        ),
        PlatformMenu(
          label: 'View',
          menus: [
            PlatformMenuItem(
              label: 'Search Sections…',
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
                    label: section.label,
                    onSelected: () => onSelect(section),
                  ),
              ],
            ),
            const PlatformProvidedMenuItem(type: .toggleFullScreen),
          ],
        ),
        const PlatformMenu(
          label: 'Window',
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
