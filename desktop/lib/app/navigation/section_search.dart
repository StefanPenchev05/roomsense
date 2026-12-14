import 'package:roomsense/shared/presentation/strings.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'section.dart';

class SectionSearch extends StatefulWidget {
  const SectionSearch({super.key});

  @override
  State<SectionSearch> createState() => _SectionSearchState();
}

class _SectionSearchState extends State<SectionSearch> {
  final _items = {for (final section in Section.values) section: GlobalKey()};
  final _scroll = ScrollController();
  List<Section> _results = [];
  List<Section> get _available =>
      Section.values.where((s) => s.visible(context)).toList();
  bool _ready = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _results = _available;
      _ready = true;
    }
  }

  int _highlight = 0;

  void _filter(String query) {
    setState(() {
      _results = _available
          .where(
            (section) =>
                section.matches(query) ||
                context
                    .tr(context.tr(section.label))
                    .toLowerCase()
                    .contains(query.toLowerCase().trim()),
          )
          .toList();
      _highlight = 0;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _move(int delta) {
    if (_results.isEmpty) return;
    setState(() => _highlight = (_highlight + delta) % _results.length);
    final item = _items[_results[_highlight]]!.currentContext;
    if (item != null) Scrollable.ensureVisible(item, alignment: .5);
  }

  void _confirm() {
    if (_results.isNotEmpty) {
      Navigator.pop(context, _results[_highlight]);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: EdgeInsets.fromLTRB(
        24,
        (MediaQuery.sizeOf(context).height * .16).clamp(24.0, 170.0),
        24,
        24,
      ),
      constraints: const BoxConstraints(maxWidth: 480, maxHeight: 490),
      clipBehavior: Clip.antiAlias,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
          const SingleActivator(LogicalKeyboardKey.enter): _confirm,
          const SingleActivator(LogicalKeyboardKey.numpadEnter): _confirm,
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  const SizedBox(width: 6),
                  Icon(LucideIcons.search, size: 19, color: colors.outline),
                  const SizedBox(width: 13),
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      style: theme.textTheme.bodyMedium?.copyWith(fontSize: 15),
                      decoration: InputDecoration(
                        hintText: context.tr('Search sections'),
                        border: InputBorder.none,
                      ),
                      onChanged: _filter,
                      onSubmitted: (_) => _confirm(),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Close search'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    if (_results.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          context.tr('No matching sections'),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    for (final (index, section) in _results.indexed)
                      ListTile(
                        key: _items[section],
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        minTileHeight: 44,
                        leading: Icon(section.icon, size: 18),
                        selected: _highlight == index,
                        selectedTileColor: colors.primaryContainer,
                        title: Text(context.tr(section.label)),
                        titleTextStyle: theme.textTheme.bodyMedium,
                        trailing: _highlight == index
                            ? const Icon(LucideIcons.cornerDownLeft, size: 16)
                            : null,
                        onTap: () => Navigator.pop(context, section),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
