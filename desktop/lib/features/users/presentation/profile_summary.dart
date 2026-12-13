import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'profile_controller.dart';

String displayName(BuildContext context, PersonalInfo info) {
  final alias = context.prefs.get(Pref.name);
  return alias.isEmpty ? info.fullName : alias;
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(
    this.info, {
    super.key,
    this.radius = 18,
    this.previewName,
  });
  final PersonalInfo? info;
  final double radius;
  final String? previewName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name =
        previewName ?? (info == null ? '…' : displayName(context, info!));
    final initials = name
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    final photo = info?.photo;
    final fallback = Center(
      child: Text(
        initials,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontSize: radius * .73,
        ),
        textScaler: TextScaler.noScaling,
      ),
    );
    return ExcludeSemantics(
      child: ClipOval(
        child: ColoredBox(
          color: theme.colorScheme.primaryContainer,
          child: SizedBox.square(
            dimension: radius * 2,
            child: photo == null
                ? fallback
                : Image.memory(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}

class ProfileSummary extends StatelessWidget {
  const ProfileSummary({super.key, required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ProfileScope.of(context);
    final info = profile.data?.info;
    if (profile.initialLoading) {
      return Skeleton(
        'Loading profile…',
        child: Row(
          children: [
            const SkeletonBar(width: 36, height: 36, radius: 18),
            if (!compact) ...[
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBar(width: 94),
                    SizedBox(height: 7),
                    SkeletonBar(width: 74, height: 10),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }
    final name = info == null
        ? context.tr('Profile unavailable')
        : displayName(context, info);
    return Row(
      children: [
        ProfileAvatar(info),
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
                  context.tr(profile.account?.owner.role ?? ''),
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
  }
}
