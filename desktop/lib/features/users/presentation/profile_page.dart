import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'profile_controller.dart';
import 'widgets/account_cards.dart';
import 'widgets/profile_banner.dart';
import 'widgets/security_cards.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.onBack,
    required this.onSettings,
  });
  final VoidCallback onBack;
  final ValueChanged<SettingsGroup> onSettings;

  @override
  Widget build(BuildContext context) {
    final model = ProfileScope.of(context);
    final theme = Theme.of(context);
    final account = model.account;
    final data = model.data;
    const gap = SizedBox(height: 16);
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width > 1050 ? 28 : 16,
            vertical: 22,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 8,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.outlined(
                            onPressed: onBack,
                            tooltip: context.tr('Back'),
                            icon: const Icon(LucideIcons.arrowLeft, size: 17),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Semantics(
                              header: true,
                              child: Text(
                                context.tr('My profile'),
                                style: theme.textTheme.headlineMedium,
                              ),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: model.busy
                            ? null
                            : () => confirmSecurityChange(
                                context,
                                ProfileEvent.logout,
                              ),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                        ),
                        icon: const Icon(LucideIcons.logOut, size: 16),
                        label: Text(context.tr('Sign out')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  LoadingRegion(
                    loading: model.initialLoading,
                    label: 'Loading profile…',
                    placeholder: const Column(
                      children: [
                        _BannerSkeleton(),
                        gap,
                        _Cards(
                          details: Panel(child: SkeletonRows(count: 6)),
                          security: Panel(
                            child: SkeletonRows(
                              count: 4,
                              icons: true,
                              rowHeight: 60,
                            ),
                          ),
                          preferences: Panel(
                            child: SkeletonRows(count: 3, icons: true),
                          ),
                          activity: Panel(
                            child: SkeletonRows(
                              count: 3,
                              icons: true,
                              rowHeight: 58,
                            ),
                          ),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (model.unavailable ||
                            data == null ||
                            account == null)
                          Panel(
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  context.tr('Profile unavailable'),
                                  style: theme.textTheme.titleSmall,
                                ),
                                TextButton(
                                  onPressed: model.load,
                                  child: Text(context.tr('Retry')),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          if (model.recovered) ...[
                            Panel(
                              child: Text(
                                context.tr(
                                  'The saved profile could not be read. Showing the simulated defaults.',
                                ),
                              ),
                            ),
                            gap,
                          ],
                          ProfileBanner(account, data.info),
                          gap,
                          _Cards(
                            details: AccountDetails(account, data),
                            preferences: PreferenceLinks(onSettings),
                            security: SecurityCard(data),
                            activity: ActivityCard(data.activity),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards({
    required this.details,
    required this.preferences,
    required this.security,
    required this.activity,
  });
  final Widget details;
  final Widget preferences;
  final Widget security;
  final Widget activity;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      const gap = SizedBox(height: 16);
      final wide =
          bounds.maxWidth >= 810 * MediaQuery.textScalerOf(context).scale(1);
      if (!wide) {
        return Column(
          children: [details, gap, security, gap, preferences, gap, activity],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 11,
            child: Column(children: [details, gap, preferences]),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 10,
            child: Column(children: [security, gap, activity]),
          ),
        ],
      );
    },
  );
}

class _BannerSkeleton extends StatelessWidget {
  const _BannerSkeleton();
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(24),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final narrow =
            bounds.maxWidth < 630 * MediaQuery.textScalerOf(context).scale(1);
        final size = narrow ? 64.0 : 88.0;
        final avatar = SkeletonBar(width: size, height: size, radius: size / 2);
        const identity = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBar(width: 186, height: 22),
            SizedBox(height: 12),
            SkeletonBar(width: 112),
            SizedBox(height: 16),
            SkeletonBar(width: 256),
          ],
        );
        const edit = SkeletonBar(width: 126, height: 42, radius: 10);
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 18, runSpacing: 8, children: [avatar, edit]),
              const SizedBox(height: 14),
              identity,
            ],
          );
        }
        return Row(
          children: [
            avatar,
            const SizedBox(width: 22),
            const Expanded(child: identity),
            edit,
          ],
        );
      },
    ),
  );
}
