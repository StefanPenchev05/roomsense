import 'package:material_ui/material_ui.dart';

import 'strings.dart';

bool _static(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.highContrastOf(context);

/// Only a pending first read should set [loading]. Keep the same child mounted
/// during refreshes so focus, scroll position and current selections survive.
class LoadingRegion extends StatelessWidget {
  const LoadingRegion({
    super.key,
    required this.loading,
    required this.label,
    required this.placeholder,
    required this.child,
  });

  final bool loading;
  final String label;
  final Widget placeholder;
  final Widget child;

  static Widget _reveal(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation.drive(Tween(begin: .68, end: 1.0)),
        child: child,
      );

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: _static(context)
        ? Duration.zero
        : const Duration(milliseconds: 160),
    reverseDuration: Duration.zero,
    transitionBuilder: _reveal,
    // Outgoing controls and their semantics must disappear immediately.
    layoutBuilder: (current, _) => current!,
    child: loading ? Skeleton(label, child: placeholder) : child,
  );
}

/// One accessible status and one synchronized pulse for a group of shapes.
/// Only the shapes animate. Panel surfaces, labels and borders stay still.
class Skeleton extends StatefulWidget {
  const Skeleton(this.label, {super.key, required this.child});
  final String label;
  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  late final _opacity = _pulse
      .drive(CurveTween(curve: Curves.easeInOut))
      .drive(Tween(begin: .62, end: 1.0));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_static(context)) {
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: context.tr(widget.label),
    excludeSemantics: true,
    child: ExcludeFocus(
      child: IgnorePointer(
        child: _Pulse(opacity: _opacity, child: widget.child),
      ),
    ),
  );
}

class _Pulse extends InheritedWidget {
  const _Pulse({required this.opacity, required super.child});
  final Animation<double> opacity;
  @override
  bool updateShouldNotify(_Pulse oldWidget) => oldWidget.opacity != opacity;
}

class SkeletonBar extends StatelessWidget {
  const SkeletonBar({super.key, this.width, this.height = 12, this.radius = 6});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final dark = theme.brightness == Brightness.dark;
    final pulse = context.dependOnInheritedWidgetOfExactType<_Pulse>();
    final bar = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: theme.colorScheme.onSurfaceVariant.withValues(
          alpha: contrast
              ? .42
              : dark
              ? .19
              : .125,
        ),
        border: contrast ? Border.all(color: theme.colorScheme.outline) : null,
      ),
    );
    return pulse == null || contrast
        ? bar
        : FadeTransition(opacity: pulse.opacity, child: bar);
  }
}

/// A section heading followed by aligned label/value rows.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({
    super.key,
    required this.count,
    this.icons = false,
    this.rowHeight = 48,
  });
  final int count;
  final bool icons;
  final double rowHeight;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SkeletonBar(width: 132, height: 17),
      const SizedBox(height: 14),
      for (var i = 0; i < count; i++)
        SizedBox(
          height: rowHeight,
          child: Row(
            children: [
              if (icons) ...[
                const SkeletonBar(width: 30, height: 30, radius: 10),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBar(width: i.isEven ? 116 : 90),
                    if (rowHeight >= 54) ...[
                      const SizedBox(height: 8),
                      const SkeletonBar(width: 76, height: 9),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SkeletonBar(width: 64, height: 18),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
