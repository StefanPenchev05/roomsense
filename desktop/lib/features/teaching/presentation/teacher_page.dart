import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction, feedback, gap;
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/teaching_session.dart';
import '../domain/teaching_profile.dart';
import 'profile_editor.dart';
import 'profile_summary.dart';
import 'teaching_scope.dart';

class TeacherPage extends StatefulWidget {
  const TeacherPage({super.key});
  static const title = 'Teacher preferences';
  @override
  State<TeacherPage> createState() => _TeacherPageState();
}

class _TeacherPageState extends State<TeacherPage> {
  late TeachingSession session;
  TeachingBook? book;
  String? failure;
  bool saving = false;
  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = TeachingScope.of(context);
    if (started && session == source) return;
    session = source;
    started = true;
    book = session.current;
    if (book == null) _load();
  }

  Future<void> _load() async {
    final source = session;
    try {
      final result = await source.load();
      if (mounted && session == source) setState(() => book = result);
    } catch (e) {
      if (mounted && session == source) {
        setState(
          () => failure = e is FormatException
              ? 'Saved teaching profiles are invalid. Your file has been left unchanged.'
              : 'Couldn’t load teaching profiles.',
        );
      }
    }
  }

  Future<void> _save(TeachingBook next, String message) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await session.save(next);
      if (!mounted) return;
      setState(() => book = next);
      feedback(context, message);
    } catch (e) {
      if (mounted) {
        feedback(
          context,
          e is AccessFailure
              ? e.message
              : 'Couldn’t save preferences. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _remove() async {
    final data = book!;
    if (await confirmAction(
          context,
          'Remove teaching profile?',
          context.tr(
            '“{0}” and its settings will be deleted from your account.',
            {'0': data.active!.name},
          ),
          'Remove',
        ) &&
        mounted) {
      await _save(data.removeActive(), 'Teaching profile removed');
    }
  }

  Future<void> _edit({
    TeachingProfile? source,
    bool duplicate = false,
    int tab = 0,
  }) async {
    if (saving) return;
    final directory = RoomScope.of(context).service?.directory;
    final locations = {
      if (directory != null)
        for (final id in directory.active)
          if (directory.entries[id]!.location.trim().isNotEmpty)
            directory.entries[id]!.location.trim(),
    };
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProfileEditor(
        session: session,
        book: book!,
        source: source,
        duplicate: duplicate,
        initialTab: tab,
        locations: locations,
      ),
    );
    if (mounted && result == true) {
      setState(() => book = session.current);
      feedback(context, 'Teaching profile saved');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.can(Permission.preferences)) return const AccessDenied();
    final theme = Theme.of(context);
    final data = book;
    final feed = OverviewScope.of(context).controller.feed;
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xfff6f8fc),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width > 1050 ? 28 : 16,
            vertical: 22,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr(TeacherPage.title),
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: data == null || saving
                            ? null
                            : () => _edit(),
                        icon: const Icon(LucideIcons.plus, size: 17),
                        label: Text(context.tr('New profile')),
                      ),
                    ],
                  ),
                  gap,
                  ListenableBuilder(
                    listenable: feed,
                    builder: (context, _) => feed.cached
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Panel(
                              child: Text(
                                context.tr(
                                  'Room data is unavailable. You can still save profiles on this device.',
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  LoadingRegion(
                    loading: data == null && failure == null,
                    label: 'Loading teaching profiles…',
                    placeholder: const Column(
                      children: [
                        Panel(child: SkeletonRows(count: 2, icons: true)),
                        gap,
                        Panel(
                          child: SkeletonRows(
                            count: 5,
                            icons: true,
                            rowHeight: 55,
                          ),
                        ),
                      ],
                    ),
                    child: data == null
                        ? Panel(
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(context.tr(failure ?? '')),
                                TextButton(
                                  onPressed: () {
                                    setState(() => failure = null);
                                    _load();
                                  },
                                  child: Text(context.tr('Retry')),
                                ),
                              ],
                            ),
                          )
                        : _content(context, data),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, TeachingBook data) {
    final theme = Theme.of(context);
    final profile =
        data.active ??
        TeachingProfile(id: data.nextId, name: context.tr('Standard lecture'));
    final starter = data.active == null;
    final isDefault = profile.id == data.defaultId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        LucideIcons.graduationCap,
                        color: theme.colorScheme.primary,
                        size: 24,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          starter ? 'No saved profiles yet' : 'Active profile',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 5),
                      if (starter)
                        Text(profile.name, style: theme.textTheme.titleLarge)
                      else
                        ChoiceButton<int>(
                          key: const ValueKey('active-teaching-profile'),
                          label: profile.name,
                          hint: context.tr('Switch profile'),
                          icon: LucideIcons.bookOpen,
                          selected: profile.id,
                          choices: {
                            for (final p in data.profiles)
                              p.id: p.id == data.defaultId
                                  ? '${p.name} · ${context.tr('Default')}'
                                  : p.name,
                          },
                          onSelect: (id) {
                            if (id != profile.id) {
                              _save(data.select(id!), 'Active profile changed');
                            }
                          },
                        ),
                    ],
                  ),
                  if (saving)
                    Semantics(
                      liveRegion: true,
                      child: Text(context.tr('Saving…')),
                    )
                  else if (starter)
                    OutlinedButton(
                      onPressed: () => _edit(source: profile),
                      child: Text(context.tr('Customise template')),
                    )
                  else ...[
                    if (isDefault)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.star,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              context.tr('Default'),
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      )
                    else
                      TextButton.icon(
                        onPressed: () => _save(
                          data.select(profile.id, makeDefault: true),
                          'Default profile changed',
                        ),
                        icon: const Icon(LucideIcons.star, size: 16),
                        label: Text(context.tr('Set as default')),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _edit(source: profile),
                      icon: const Icon(LucideIcons.pencil, size: 15),
                      label: Text(context.tr('Edit profile')),
                    ),
                    TextButton.icon(
                      onPressed: () => _edit(source: profile, duplicate: true),
                      icon: const Icon(LucideIcons.copy, size: 16),
                      label: Text(context.tr('Duplicate')),
                    ),
                    IconButton(
                      tooltip: context.tr('Remove profile'),
                      onPressed: _remove,
                      icon: Icon(
                        LucideIcons.trash2,
                        size: 17,
                        semanticLabel: context.tr('Remove profile'),
                      ),
                    ),
                  ],
                ],
              ),
              if (starter || profile.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  starter
                      ? context.tr(
                          'Start with these example targets or create a profile for a different activity.',
                        )
                      : profile.description,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
        gap,
        ProfileSummary(
          profile,
          now: session.clock(),
          edit: (tab) => _edit(source: profile, tab: tab),
        ),
      ],
    );
  }
}
