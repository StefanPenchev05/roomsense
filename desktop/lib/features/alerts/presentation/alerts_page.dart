import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key});

  static const title = 'Alerts and notifications';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Review changes in room conditions and choose which events should trigger a notification.',
  );
}
