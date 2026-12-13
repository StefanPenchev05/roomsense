import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class SystemHealthPage extends StatelessWidget {
  const SystemHealthPage({super.key});

  static const title = 'System health';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Check the Raspberry Pi server, its services, and the connections to your sensor network.',
  );
}
