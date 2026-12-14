import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/rooms/presentation/widgets/room_common.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/settings_services.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/teaching/presentation/profile_draft.dart';
import 'package:roomsense/features/teaching/presentation/profile_editor.dart';
import 'package:roomsense/features/teaching/presentation/teaching_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/recommendation_session.dart';
import '../domain/recommendation.dart';
import 'decision_tree.dart';
import 'evidence_text.dart';
import 'recommendation_scope.dart';
import 'request_card.dart';
import 'room_results.dart';

class RecommendationPage extends StatefulWidget {
  const RecommendationPage({super.key});
  static const title = 'Room recommendations';
  @override
  State<RecommendationPage> createState() => _RecommendationPageState();
}

enum _Tab { ranked, tree, excluded }

class _RecommendationPageState extends State<RecommendationPage> {
  late RecommendationSession session;
  TeachingBook? book;
  Request? request;
  Recommendation? result;
  RoomDecision? selected;
  final compared = <String>{};
  final scroll = ScrollController();
  bool busy = false,
      temporary = false,
      history = false,
      historical = false,
      comparing = false;
  bool initialized = false, loadFailed = false;
  String? failure;
  _Tab tab = _Tab.ranked;
  Timer? expiry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    session = RecommendationScope.of(context);
    _load();
  }

  @override
  void dispose() {
    expiry?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final teaching = TeachingScope.of(context);
    try {
      await Future.wait([session.load(), teaching.load()]);
      if (!mounted) return;
      setState(() {
        book = teaching.current;
        final previous = session.resume(book!);
        if (previous != null) {
          _setRequest(previous.request);
          result = previous;
          _watchTime();
        } else if (book?.active case final profile?) {
          _choose(profile);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loadFailed = true;
          failure = e is FormatException
              ? 'Invalid profile or history file. Saved data was left unchanged.'
              : 'Couldn’t load recommendations.';
        });
      }
    }
  }

  void _top() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void _resetView() {
    selected = null;
    compared.clear();
    comparing = false;
    tab = _Tab.ranked;
    history = false;
    failure = null;
  }

  void _setRequest(Request next, {bool adjusted = true}) {
    _resetView();
    request = next;
    temporary = adjusted;
    result = null;
    historical = false;
    _watchTime();
  }

  void _choose(TeachingProfile profile) {
    final display = context.display;
    final draft = ProfileDraft(
      profile,
      display,
      id: profile.id,
      name: profile.name,
    );
    final tomorrow = display.midnight(
      display.local(session.clock()),
      offset: 1,
    );
    draft.startsAt ??= display.timeOn(tomorrow, 9, 0).toUtc();
    _setRequest(Request(draft.build()), adjusted: profile.startsAt == null);
  }

  void _watchTime() {
    expiry?.cancel();
    final now = session.clock();
    final deadlines = [
      ?request?.profile.availableFrom,
      ...?result?.expirations,
    ].where((t) => t.isAfter(now)).toList()..sort();
    if (deadlines.isEmpty) return;
    expiry = Timer(
      deadlines.first.difference(now) + const Duration(milliseconds: 1),
      () {
        if (mounted) setState(_watchTime);
      },
    );
  }

  Future<void> _adjust() async {
    final directory = RoomScope.of(context).service?.directory;
    final source = request!;
    final teaching = TeachingScope.of(context);
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProfileEditor(
        session: teaching,
        book: book!,
        source: source.profile,
        duplicate: false,
        initialTab: 1,
        locations: {
          if (directory != null)
            for (final id in directory.active)
              for (final place in [
                directory.entries[id]!.location.isEmpty
                    ? directory.entries[id]!.code
                    : directory.entries[id]!.location,
              ])
                if (place.isNotEmpty) place,
        },
        onApply: (profile) {
          if (!mounted) return;
          final next = Request(profile);
          setState(
            () => _setRequest(
              Request(
                profile,
                requireLocation:
                    source.requireLocation && next.locations.isNotEmpty,
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _run() async {
    if (busy) return;
    final input = request!;
    final feed = OverviewScope.of(context).controller.feed;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await feed.refresh();
      if (!mounted) return;
      final data = feed.snapshot;
      final service = RoomScope.of(context).service;
      if (feed.failed ||
          feed.loading ||
          data == null ||
          !data.online ||
          !data.apiReady) {
        setState(
          () => failure =
              'Room service unavailable. Retry with a current connection.',
        );
        return;
      }
      if (data.historyRooms.isEmpty) {
        setState(() => failure = 'No registered classrooms.');
        return;
      }
      if (service == null && data.inventory.isEmpty) {
        setState(
          () => failure =
              'No devices are reporting. Measurements cannot be verified.',
        );
        return;
      }
      if (service == null ||
          service.saving ||
          data.revision != service.log.changes.length) {
        setState(() => failure = 'Room information is unavailable. Try again.');
        return;
      }
      final evaluated = await session.generate(
        input,
        service.directory,
        data,
        source: book,
      );
      if (!mounted || request != input) return;
      setState(() {
        _resetView();
        result = evaluated;
        _watchTime();
      });
      _top();
    } catch (e) {
      if (mounted) {
        setState(
          () => failure = e is AccessFailure
              ? e.message
              : 'Couldn’t complete the request. Check the period and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _inspect(RoomDecision r) {
    setState(() => selected = r);
    _top();
  }

  void _close() {
    setState(() {
      selected = null;
      comparing = false;
    });
    _top();
  }

  void _repeat(Recommendation row) {
    setState(() => _setRequest(row.request));
    _top();
    if (request!.validAt(session.clock())) {
      _run();
    } else {
      _adjust();
    }
  }

  Widget _message(String label, {Widget? action}) => Panel(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        Semantics(liveRegion: true, child: Text(context.tr(label))),
        ?action,
      ],
    ),
  );

  Widget _history() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session.history.isEmpty) _message('No previous recommendations.'),
        for (final (i, row) in session.history.indexed) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelTitle(
                  row.request.profile.name,
                  trailing: Text(
                    context.tr('Evaluated {0}', {
                      '0': context.display.timestamp(row.at),
                    }),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text(context.period(row.request.profile)),
                const SizedBox(height: 8),
                Text(
                  context.tr('{0} eligible · {1} excluded', {
                    '0': row.ranked.length,
                    '1': row.excluded.length,
                  }),
                ),
                for (final r in row.ranked)
                  Text(
                    '${row.rank(r)}. ${r.name} · ${context.display.percent(r.score! / 10)}',
                    style: theme.textTheme.titleSmall,
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      key: ValueKey('history-$i'),
                      onPressed: () {
                        setState(() {
                          _resetView();
                          historical = true;
                          request = row.request;
                          result = row;
                        });
                        _top();
                      },
                      child: Text(context.tr('View snapshot')),
                    ),
                    TextButton(
                      onPressed: () => _repeat(row),
                      child: Text(context.tr('Repeat request')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          roomGap,
        ],
      ],
    );
  }

  Widget _results(Recommendation row) {
    final entries = tab == _Tab.excluded ? row.excluded : row.ranked;
    if (selected case final r?) return RoomExplanation(row, r, close: _close);
    if (comparing) {
      return RoomComparison(row, [
        for (final r in row.ranked)
          if (compared.contains(r.id)) r,
      ], close: _close);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in {
                  _Tab.ranked: '${context.tr('Ranked')} · ${row.ranked.length}',
                  _Tab.tree: context.tr('Decision tree'),
                  _Tab.excluded:
                      '${context.tr('Excluded')} · ${row.excluded.length}',
                }.entries)
                  ChoiceChip(
                    key: ValueKey('tab-${entry.key.name}'),
                    label: Text(entry.value),
                    selected: tab == entry.key,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => tab = entry.key),
                  ),
              ],
            ),
            if (tab == _Tab.ranked && row.ranked.length > 1)
              OutlinedButton.icon(
                key: const ValueKey('show-comparison'),
                icon: const Icon(LucideIcons.columns2, size: 16),
                onPressed: compared.length < 2
                    ? null
                    : () {
                        setState(() => comparing = true);
                        _top();
                      },
                label: Text(
                  context.tr('Compare ({0})', {'0': compared.length}),
                ),
              ),
          ],
        ),
        roomGap,
        if (tab == _Tab.tree)
          DecisionTree(row, _inspect)
        else if (entries.isEmpty)
          _message(
            tab == _Tab.excluded
                ? 'All classrooms passed.'
                : row.rooms.every((r) => r.checks[Stage.period] != Verdict.pass)
                ? 'No confirmed availability for this period. Review schedules or change the time.'
                : 'No eligible classrooms. Check the exclusions or revise your request.',
            action: tab == _Tab.ranked
                ? TextButton(
                    onPressed: () => setState(() => tab = _Tab.excluded),
                    child: Text(context.tr('Review exclusions')),
                  )
                : null,
          )
        else
          RoomGrid(
            [
              for (final r in entries)
                ResultCard(
                  row,
                  r,
                  inspect: () => _inspect(r),
                  selected: compared.contains(r.id),
                  compare: !r.eligible || entries.length < 2
                      ? null
                      : () => setState(() {
                          if (!compared.add(r.id)) compared.remove(r.id);
                        }),
                ),
            ],
            minimum: 455,
            maxColumns: 2,
          ),
      ],
    );
  }

  Widget _workspace() {
    final teaching = SettingsServices.of(context).openTeaching;
    if (loadFailed) {
      return _message(
        failure!,
        action: TextButton(
          onPressed: () {
            setState(() {
              loadFailed = false;
              failure = null;
            });
            _load();
          },
          child: Text(context.tr('Retry')),
        ),
      );
    }
    if (book == null) return const SizedBox.shrink();
    if (history) return _history();
    final input = request;
    if (input == null) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PanelTitle(context.tr('No saved profiles yet')),
            roomGap,
            Text(
              context.tr(
                'No scores yet. Save a teaching profile to compare classrooms.',
              ),
            ),
            roomGap,
            FilledButton.icon(
              icon: const Icon(LucideIcons.graduationCap, size: 17),
              onPressed: teaching,
              label: Text(context.tr('Open Teacher preferences')),
            ),
          ],
        ),
      );
    }
    final feed = OverviewScope.of(context).controller.feed;
    final row = result;
    final stale =
        !historical &&
        row != null &&
        (feed.failed ||
            feed.cached ||
            session.outdated(
              feed.snapshot,
              RoomScope.of(context).service?.directory,
            ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (historical) ...[
          _message(
            'Historical snapshot · Measurements and decisions are frozen.',
            action: TextButton(
              onPressed: () => _repeat(row!),
              child: Text(context.tr('Repeat request')),
            ),
          ),
          roomGap,
        ],
        if (selected == null && !comparing) ...[
          AbsorbPointer(
            absorbing: busy,
            child: RequestCard(
              input,
              book: book!,
              now: session.clock(),
              result: row,
              historical: historical,
              temporary: temporary,
              busy: busy,
              adjust: _adjust,
              openTeaching: teaching,
              select: (profile) => setState(() => _choose(profile)),
              apply: (next) => setState(() => _setRequest(next)),
              run: _run,
            ),
          ),
          roomGap,
        ],
        if (busy) ...[
          LinearProgressIndicator(
            semanticsLabel: context.tr('Evaluating rooms…'),
          ),
          roomGap,
        ],
        if (failure != null) ...[
          _message(
            failure!,
            action: TextButton(
              onPressed: _run,
              child: Text(context.tr('Retry')),
            ),
          ),
          roomGap,
        ] else if (!historical &&
            !busy &&
            (feed.failed || feed.snapshot?.online == false)) ...[
          _message(
            'Room service unavailable. Retry with a current connection.',
          ),
          roomGap,
        ],
        if (row != null) ...[
          if (stale) ...[
            _message(
              'Outdated results · Inputs have changed or expired. Refresh before using these scores.',
            ),
            roomGap,
          ],
          Text(
            context.tr('Evaluated {0}', {
              '0': context.display.timestamp(row.at),
            }),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          _results(row),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (![
      Permission.preferences,
      Permission.rooms,
      Permission.live,
    ].every(context.can)) {
      return const AccessDenied();
    }
    final theme = Theme.of(context);
    final feed = OverviewScope.of(context).controller.feed;
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xfff6f8fc),
        child: SingleChildScrollView(
          controller: scroll,
          padding: EdgeInsets.symmetric(
            vertical: 22,
            horizontal: MediaQuery.sizeOf(context).width > 1050 ? 28 : 16,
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
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr(
                            history
                                ? 'Recommendation history'
                                : RecommendationPage.title,
                          ),
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (historical && !history)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _resetView();
                                  result = null;
                                  request = null;
                                  historical = false;
                                  if (book?.active case final profile?) {
                                    _choose(profile);
                                  }
                                });
                                _top();
                              },
                              child: Text(context.tr('New request')),
                            ),
                          OutlinedButton.icon(
                            key: const ValueKey('recommendation-history'),
                            onPressed: busy || book == null
                                ? null
                                : () {
                                    setState(() => history = !history);
                                    _top();
                                  },
                            icon: Icon(
                              history
                                  ? LucideIcons.arrowLeft
                                  : LucideIcons.history,
                              size: 16,
                            ),
                            label: Text(
                              context.tr(history ? 'Back' : 'History'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      'Simulation · Current readings, illustrative safety checks and sample schedules. No booking or forecast.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  roomGap,
                  ListenableBuilder(
                    listenable: feed,
                    builder: (context, _) => LoadingRegion(
                      loading:
                          !loadFailed &&
                          (book == null ||
                              !history &&
                                  result == null &&
                                  !busy &&
                                  feed.initialLoading),
                      label: 'Loading recommendations…',
                      placeholder: const Column(
                        children: [
                          Panel(
                            child: SkeletonRows(
                              count: 3,
                              icons: true,
                              rowHeight: 48,
                            ),
                          ),
                          roomGap,
                          Panel(
                            child: SkeletonRows(
                              count: 4,
                              icons: true,
                              rowHeight: 56,
                            ),
                          ),
                        ],
                      ),
                      child: _workspace(),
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
