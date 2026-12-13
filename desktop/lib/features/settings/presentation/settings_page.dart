import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const title = 'Application settings';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description: 'Choose display preferences, measurement units, and connection settings for RoomSense.',
  );
}
