import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class DevicesPage extends StatelessWidget {
  const DevicesPage({super.key});

  static const title = 'IoT device management';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Register sensor nodes, assign them to rooms, and check their connections.',
  );
}
