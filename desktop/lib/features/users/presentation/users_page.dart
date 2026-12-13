import 'package:flutter/widgets.dart';
import 'package:roomsense/shared/presentation/section_placeholder.dart';

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  static const title = 'Users and authentication';

  @override
  Widget build(BuildContext context) => const SectionPlaceholder(
    title: title,
    description:
        'Manage user accounts, sign-in permissions, and access to RoomSense.',
  );
}
