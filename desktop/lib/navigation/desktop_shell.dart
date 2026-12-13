import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/section_placeholder.dart';
import 'macos_menu.dart';
import 'section.dart';
import 'section_search.dart';
import 'sidebar.dart';
import 'toolbar.dart';

class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key, required this.onToggleTheme});

  final VoidCallback onToggleTheme;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  Section _current = Section.overview;
  bool _collapsed = false;

  void _select(Section section) {
    _scaffold.currentState?.closeDrawer();
    setState(() => _current = section);
  }

  Future<void> _search() async {
    if (ModalRoute.isCurrentOf(context) != true) return;
    _scaffold.currentState?.closeDrawer();
    final selected = await showDialog<Section>(
      context: context,
      builder: (_) => const SectionSearch(),
    );
    if (mounted && selected != null) _select(selected);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 600;
    final useDrawer = width < 880;
    final rail = useDrawer || _collapsed;

    Sidebar sidebar({required bool compact}) => Sidebar(
      compact: compact,
      current: _current,
      onSelect: _select,
      onSearch: _search,
    );

    return MacOSMenu(
      onSearch: _search,
      onSelect: (section) {
        if (ModalRoute.isCurrentOf(context) != true) {
          Navigator.of(context).pop();
        }
        _select(section);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _search,
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _search,
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            key: _scaffold,
            drawer: useDrawer
                ? Drawer(
                    width: Sidebar.width,
                    shape: const RoundedRectangleBorder(),
                    child: sidebar(compact: false),
                  )
                : null,
            body: Row(
              children: [
                if (!narrow) sidebar(compact: rail),
                Expanded(
                  child: Column(
                    children: [
                      WorkspaceToolbar(
                        current: _current,
                        collapsed: rail,
                        onMenu: () {
                          if (useDrawer) {
                            _scaffold.currentState!.openDrawer();
                          } else {
                            setState(() => _collapsed = !_collapsed);
                          }
                        },
                        onToggleTheme: widget.onToggleTheme,
                        onAlerts: () => _select(Section.alerts),
                        onSearch: narrow ? _search : null,
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          child: _pageFor(_current),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Replace individual cases with feature widgets as they become available.
  Widget _pageFor(Section section) =>
      SectionPlaceholder(key: ValueKey(section), section: section);
}
