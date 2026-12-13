import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:material_ui/material_ui.dart';

import 'session_scope.dart';

class ProfileSummary extends StatelessWidget {
  const ProfileSummary({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = SessionScope.of(context);
    return FutureBuilder(
      key: ObjectKey(session),
      future: session.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;
        final alias = context.prefs.get(Pref.name);
        final name = alias.isNotEmpty && user != null
            ? alias
            : user?.name ??
                  (snapshot.hasError
                      ? context.tr('Profile unavailable')
                      : context.tr('Loading profile…'));
        final role = context.tr(user?.role ?? '');
        final initials = user == null ? '…' : _initials(name);
        return Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: colors.primaryContainer,
              child: Text(
                initials,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colors.primary,
                  fontSize: 13,
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      role,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  String _initials(String name) => name
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word.characters.first)
      .join()
      .toUpperCase();
}
