import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});

  static const title = 'Historical data and analytics';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Explore past measurements and compare trends across rooms and time periods.',
  );
}
