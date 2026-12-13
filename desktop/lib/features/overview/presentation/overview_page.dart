import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  static const title = 'Overview dashboard';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Check room conditions, device status, and active alerts across your building.',
  );
}
