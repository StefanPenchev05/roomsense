import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../../domain/preferences.dart';

const _icons = {
  SettingsGroup.appearance: LucideIcons.palette,
  SettingsGroup.measurements: LucideIcons.ruler,
  SettingsGroup.region: LucideIcons.globe,
  SettingsGroup.monitoring: LucideIcons.activity,
  SettingsGroup.notifications: LucideIcons.bell,
  SettingsGroup.connection: LucideIcons.server,
  SettingsGroup.storage: LucideIcons.database,
  SettingsGroup.account: LucideIcons.circleUser,
  SettingsGroup.about: LucideIcons.info,
};

class SettingsTabs extends StatefulWidget {
  const SettingsTabs({super.key, this.groups = SettingsGroup.values});
  final List<SettingsGroup> groups;

  @override
  State<SettingsTabs> createState() => _SettingsTabsState();
}

class _SettingsTabsState extends State<SettingsTabs> {
  final _scroll = TabBarScrollController();
  late final _labels = [for (final _ in widget.groups) GlobalKey()];

  bool _before = false;
  bool _after = false;

  bool _updateEdges(ScrollMetrics metrics) {
    final before = metrics.extentBefore > .5;
    final after = metrics.extentAfter > .5;
    if (_before != before || _after != after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
    return false;
  }

  // TabBar centres a tab on selection. Also keep it in view when the
  // viewport, translation or text size changes without a new selection.
  bool _onResize(ScrollMetricsNotification event) {
    final current =
        _labels[DefaultTabController.of(context).index].currentContext;
    if (current != null) {
      Scrollable.ensureVisible(current, alignment: .5);
    }
    return _updateEdges(_scroll.position);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _page(int direction) {
    final position = _scroll.position;
    final target =
        (position.pixels + direction * position.viewportDimension * .75).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _arrow({required bool back}) {
    final enabled = back ? _before : _after;
    return SizedBox.square(
      dimension: 40,
      child: IconButton(
        tooltip: context.tr(back ? 'Scroll tabs left' : 'Scroll tabs right'),
        onPressed: enabled ? () => _page(back ? -1 : 1) : null,
        icon: Icon(
          back ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
          size: 17,
        ),
      ),
    );
  }

  Widget _strip(Widget tabs, bool overflow) {
    final surface = Theme.of(context).colorScheme.surface;
    final clear = surface.withValues(alpha: 0);
    return Row(
      children: [
        Visibility(visible: overflow, child: _arrow(back: true)),
        Expanded(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: _onResize,
            child: NotificationListener<ScrollNotification>(
              onNotification: (event) => _updateEdges(event.metrics),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  gradient: overflow
                      ? LinearGradient(
                          colors: [
                            _before ? surface : clear,
                            clear,
                            clear,
                            _after ? surface : clear,
                          ],
                          stops: const [0, .035, .965, 1],
                        )
                      : null,
                ),
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: tabs,
                ),
              ),
            ),
          ),
        ),
        Visibility(visible: overflow, child: _arrow(back: false)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.titleSmall!.copyWith(fontSize: 13.5);
    final labels = [for (final group in widget.groups) context.tr(group.label)];
    final scaler = MediaQuery.textScalerOf(context);
    const radius = BorderRadius.all(Radius.circular(10));
    const iconSize = 16.0, gap = 6.0;
    return Panel(
      padding: const EdgeInsets.all(6),
      child: LayoutBuilder(
        builder: (context, bounds) {
          // Share spare space across tabs without truncating longer translations.
          final labelWidth = labels.fold<double>(
            0,
            (sum, text) =>
                sum +
                TextPainter.computeWidth(
                  text: TextSpan(text: text, style: style),
                  textDirection: Directionality.of(context),
                  textScaler: scaler,
                ),
          );
          final padding =
              ((bounds.maxWidth - labelWidth) / labels.length -
                  iconSize -
                  gap) /
              2;
          final overflow = padding < 7;
          return _strip(
            TabBar(
              isScrollable: true,
              scrollController: _scroll,
              tabAlignment: TabAlignment.start,
              labelColor: colors.primary,
              unselectedLabelColor: colors.onSurfaceVariant,
              labelStyle: style,
              unselectedLabelStyle: style,
              labelPadding: EdgeInsets.symmetric(
                horizontal: overflow ? 12 : padding,
              ),
              dividerHeight: 0,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: radius,
              ),
              splashBorderRadius: radius,
              tabs: [
                for (final (index, item) in widget.groups.indexed)
                  Tab(
                    key: ValueKey(item),
                    height: 40,
                    child: Row(
                      key: _labels[index],
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_icons[item], size: iconSize),
                        const SizedBox(width: gap),
                        Text(labels[index]),
                      ],
                    ),
                  ),
              ],
            ),
            overflow,
          );
        },
      ),
    );
  }
}
