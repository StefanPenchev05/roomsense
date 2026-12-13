import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class MonitoringPage extends StatelessWidget {
  const MonitoringPage({super.key});

  static const title = 'Real-time monitoring';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Follow temperature, humidity, CO₂, and sound levels as sensors report new readings.',
  );
}
