import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  static const title = 'Room management';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description:
        'Organize your rooms and see which sensors are assigned to each space.',
  );
}
