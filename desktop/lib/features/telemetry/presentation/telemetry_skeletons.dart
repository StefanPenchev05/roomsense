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
        SkeletonBar(width: width, height: 36, radius: 9),
    ],
  );
}

/// Reserve the plot and its axis labels without implying sensor readings.
class ChartSkeleton extends StatelessWidget {
  const ChartSkeleton({super.key, required this.height, this.summary = false});
  final double height;
  final bool summary;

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
        if (summary) ...[
          const SizedBox(height: 20),
          const Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              SkeletonBar(width: 100, height: 32),
              SkeletonBar(width: 82, height: 32),
              SkeletonBar(width: 94, height: 32),
            ],
          ),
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
        const SizedBox(height: 22),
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
  const TableSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Panel(
    child: LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = (bounds.maxWidth / (100 * scale)).floor().clamp(2, 7);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBar(width: 136, height: 17),
            const SizedBox(height: 12),
            for (var row = 0; row < 7; row++)
              SizedBox(
                height: row == 0 ? 34 : 50,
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
    ),
  );
}
