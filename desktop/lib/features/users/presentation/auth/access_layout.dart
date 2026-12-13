import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/shared/presentation/study_illustration.dart';

class AccessLayout extends StatelessWidget {
  const AccessLayout({
    super.key,
    required this.child,
    required this.controller,
    required this.simulation,
  });
  final Widget child;
  final ScrollController? controller;
  final Widget? simulation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final wide = MediaQuery.widthOf(context) >= 960;
    final compact = MediaQuery.widthOf(context) < 550;
    final short = MediaQuery.heightOf(context) < 680;
    return Scaffold(
      backgroundColor: colors.surfaceContainerLow,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: wide ? const Alignment(-.55, 0) : Alignment.topCenter,
            radius: .98,
            colors: [
              colors.primary.withValues(alpha: .085),
              colors.primary.withValues(alpha: 0),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 14 : 30,
                  vertical: short ? 6 : (compact ? 10 : 18),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/mark.png',
                      width: 36,
                      height: 36,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'RoomSense',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                    ),
                    ?simulation,
                    const SizedBox(width: 6),
                    if (controller != null) const _Preferences(),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    controller: controller,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1190),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              compact ? 12 : 28,
                              short ? 4 : 12,
                              compact ? 12 : (wide ? 42 : 28),
                              short ? 10 : (box.maxHeight > 700 ? 70 : 24),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (wide)
                                  const Expanded(child: StudyIllustration()),
                                Flexible(
                                  flex: wide ? 0 : 1,
                                  child: Container(
                                    width: 464,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 21 : 34,
                                      vertical: short
                                          ? 18
                                          : (compact ? 21 : 34),
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color:
                                            MediaQuery.highContrastOf(context)
                                            ? colors.outline
                                            : colors.outlineVariant,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x0F193666),
                                          blurRadius: 38,
                                          offset: Offset(0, 14),
                                        ),
                                        BoxShadow(
                                          color: Color(0x07193666),
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: child,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keep the same public layout while the saved identity is unknown. No
/// sign-in fields or account-specific navigation are mounted during restore.
class AccessSkeleton extends StatelessWidget {
  const AccessSkeleton({super.key, required this.preferences});
  final bool preferences;

  @override
  Widget build(BuildContext context) {
    final label = preferences ? 'Loading preferences…' : 'Restoring session…';
    return AccessLayout(
      controller: null,
      simulation: null,
      child: Skeleton(
        label,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(label),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            const SkeletonBar(width: 234),
            for (var field = 0; field < 2; field++) ...[
              const SizedBox(height: 26),
              const SkeletonBar(width: 78),
              const SizedBox(height: 10),
              const SkeletonBar(height: 46, radius: 11),
            ],
            const SizedBox(height: 24),
            const SkeletonBar(width: 128),
            const SizedBox(height: 24),
            const SkeletonBar(height: 44, radius: 11),
            const SizedBox(height: 24),
            const Center(child: SkeletonBar(width: 186)),
          ],
        ),
      ),
    );
  }
}

class _Preferences extends StatelessWidget {
  const _Preferences();

  @override
  Widget build(BuildContext context) {
    final prefs = context.prefs;
    final theme = prefs.get(Pref.theme);
    final language = prefs.get(Pref.language);
    final themes = {
      'system': context.tr('System default'),
      'light': context.tr('Light'),
      'dark': context.tr('Dark'),
    };
    final languages = {
      'system': context.tr('System default'),
      'en': 'English',
      'fr': 'Français',
    };
    final compact =
        MediaQuery.widthOf(context) <
        780 * MediaQuery.textScalerOf(context).scale(1);
    Widget option(
      Setting<String> key,
      String name,
      IconData icon,
      String selection,
      Map<String, String> labels,
    ) {
      void set(String? value) => context.settings.set(key, value!);
      if (compact) {
        return PopupMenuButton<String>(
          tooltip: context.tr(name),
          initialValue: selection,
          icon: Icon(icon),
          onSelected: set,
          itemBuilder: (_) => [
            for (final item in labels.entries)
              PopupMenuItem(value: item.key, child: Text(item.value)),
          ],
        );
      }
      return ChoiceButton<String>(
        label: selection == 'system' ? context.tr(name) : labels[selection]!,
        hint: context.tr(name),
        icon: icon,
        selected: selection,
        choices: labels,
        onSelect: set,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        option(
          Pref.language,
          'Language',
          LucideIcons.globe,
          language,
          languages,
        ),
        const SizedBox(width: 8),
        option(
          Pref.theme,
          'Appearance',
          switch (theme) {
            'dark' => LucideIcons.moon,
            'light' => LucideIcons.sun,
            _ => LucideIcons.sunMoon,
          },
          theme,
          themes,
        ),
      ],
    );
  }
}
