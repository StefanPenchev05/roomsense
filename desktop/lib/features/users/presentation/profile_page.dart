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
                  if (model.unavailable)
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
                  else if (data == null || account == null)
                    Panel(child: Text(context.tr('Loading profile…')))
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
                    LayoutBuilder(
                      builder: (context, bounds) {
                        final wide =
                            bounds.maxWidth >=
                            810 *
                                MediaQuery.textScalerOf(context).scale(14) /
                                14;
                        final details = AccountDetails(account, data);
                        final preferences = PreferenceLinks(onSettings);
                        final security = SecurityCard(data);
                        final activity = ActivityCard(data.activity);
                        if (!wide) {
                          return Column(
                            children: [
                              details,
                              gap,
                              security,
                              gap,
                              preferences,
                              gap,
                              activity,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 11,
                              child: Column(
                                children: [details, gap, preferences],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 10,
                              child: Column(
                                children: [security, gap, activity],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

