import 'package:material_ui/material_ui.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

import 'telemetry_widgets.dart';

class FilterSkeleton extends StatelessWidget {
  const FilterSkeleton({super.key, required this.widths});
  final List<double> widths;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final width in widths)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SkeletonBar(width: width, height: 36, radius: 9),
        ),
    ],
  );
}

/// Reserve the plot and its axis labels without implying sensor readings.
class ChartSkeleton extends StatelessWidget {
  const ChartSkeleton({
    super.key,
    required this.height,
    this.summary,
    this.footer,
  });
  final double height;
  final Widget? summary;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            SkeletonBar(width: 30, height: 30, radius: 9),
            SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: SkeletonBar(width: 140, height: 16),
              ),
            ),
            SizedBox(width: 14),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: SkeletonBar(width: 128, height: 26),
              ),
            ),
          ],
        ),
        if (summary != null) ...[
          const SizedBox(height: 5),
          const SkeletonBar(width: 198, height: 10),
          const SizedBox(height: 24),
          summary!,
        ],
        const SizedBox(height: 18),
        SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 5; i++)
                const Row(
                  children: [
                    SkeletonBar(width: 22, height: 9),
                    SizedBox(width: 12),
                    Expanded(child: SkeletonBar(height: 1)),
                  ],
                ),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(width: 22),
                  SkeletonBar(width: 32, height: 9),
                  SkeletonBar(width: 32, height: 9),
                  SkeletonBar(width: 32, height: 9),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: footer == null ? 22 : 8),
        footer ??
            const Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                SkeletonBar(width: 72),
                SkeletonBar(width: 78),
                SkeletonBar(width: 64),
              ],
            ),
      ],
    ),
  );
}

/// Match the visible number of table columns to the available space.
class TableSkeleton extends StatelessWidget {
  const TableSkeleton({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final table = LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final width = bounds.maxWidth / scale;
        final columns = compact
            ? (width >= 345 ? 5 : 2)
            : (width / 100).floor().clamp(2, 7);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!compact) ...[
              const SkeletonBar(width: 136, height: 17),
              const SizedBox(height: 12),
            ],
            for (var row = 0; row < 7; row++)
              SizedBox(
                height: compact
                    ? 29 * scale
                    : row == 0
                    ? 34
                    : 50,
                child: Row(
                  children: [
                    for (var i = 0; i < columns; i++)
                      Expanded(
                        flex: i == 0 ? 2 : 1,
                        child: Align(
                          alignment: i == 0
                              ? Alignment.centerLeft
                              : Alignment.center,
                          child: FractionallySizedBox(
                            widthFactor: (i + row).isEven ? .54 : .68,
                            child: SkeletonBar(height: row == 0 ? 9 : 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    return compact ? table : Panel(child: table);
  }
}
