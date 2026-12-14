import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction, feedback, gap;
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/directory_query.dart';
import '../domain/account.dart';
import '../domain/authentication.dart';
import 'access_scope.dart';
import 'profile_summary.dart';
import 'widgets/account_cards.dart';

part 'administration/member_list.dart';
part 'administration/member_details.dart';
part 'administration/account_editor.dart';
part 'administration/access_history.dart';
part 'administration/role_list.dart';

enum AccessTab {
  users('Users', LucideIcons.users),
  roles('Roles & permissions', LucideIcons.shieldCheck),
  sessions('Sessions', LucideIcons.monitor),
  audit('Audit history', LucideIcons.history);

  const AccessTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});
  static const title = 'Users & access';
  @override
  Widget build(BuildContext context) {
    final source = AccessScope.of(context)?.access;
    if (source == null || !source.allows(Permission.users)) {
      return const AccessDenied();
    }
    return _Workspace(source, key: ObjectKey(source));
  }
}

String _failure(Object e) => switch (e) {
  AccessFailure f => f.message,
  AuthFailure f => f.message,
  _ => AuthFailure.unavailable.message,
};

class _Workspace extends StatefulWidget {
  const _Workspace(this.source, {super.key});
  final SessionAccess source;
  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<_Workspace> {
  final scroll = ScrollController();
  AccessTab tab = AccessTab.users;
  SessionAccess get source => widget.source;
  late final StreamSubscription<String?> subscription;
  Timer? expiry;
  DirectoryReport? data;
  String? selected, error;
  bool busy = false, loading = false, refreshAgain = false;
  String query = '';
  AppRole? role;
  bool? active;
  UserOrder order = UserOrder.newest;

  @override
  void initState() {
    super.initState();
    subscription = source.changes.listen((_) {
      if (mounted && !busy) load();
    });
    load();
  }

  @override
  void dispose() {
    subscription.cancel();
    expiry?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) {
      refreshAgain = true;
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final report = await source.directory().timeout(
        const Duration(seconds: 12),
      );
      if (!mounted) return;
      data = report;
      expiry?.cancel();
      final dates = report.active().map((s) => s.expires).toList()..sort();
      if (dates.isNotEmpty) {
        expiry = Timer(dates.first.difference(report.time), load);
      }
    } catch (e) {
      error = _failure(e);
    } finally {
      if (mounted) {
        setState(() => loading = false);
        if (refreshAgain) {
          refreshAgain = false;
          load();
        }
      }
    }
  }

  void update(VoidCallback fn) => setState(fn);
  void show(AccessTab value, {String? id}) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      tab = value;
      selected = id;
    });
  }

  void inspect(Member member) => show(AccessTab.users, id: member.id);
  Future<void> perform(
    String title,
    String message,
    String action,
    Future<void> Function() change, {
    String success = 'Changes saved',
  }) async {
    if (busy ||
        !await confirmAction(context, title, message, action) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await change();
      if (mounted && source.allows(Permission.users)) {
        feedback(context, success);
        await load();
      }
    } catch (e) {
      if (mounted) feedback(context, _failure(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editor([Member? member]) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AccountEditor(source, member),
    );
    if (!mounted || ok != true) return;
    if (member == null) {
      setState(() {
        role = null;
        active = null;
        order = UserOrder.newest;
        query = '';
      });
      show(AccessTab.users);
    }
    feedback(
      context,
      member == null
          ? 'Account created. Use Forgot password to set the first password.'
          : 'Changes saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final report = data;
    final member = report?.members[selected];
    final initial = loading && report == null;
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? colors.surfaceContainerLow
            : const Color(0xfff6f8fc),
        child: SingleChildScrollView(
          controller: scroll,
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
                  _bar([
                    Semantics(
                      header: true,
                      child: Text(
                        context.tr(UsersPage.title),
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        IconButton.outlined(
                          tooltip: context.tr('Refresh users'),
                          onPressed: busy || loading ? null : load,
                          icon: const Icon(LucideIcons.refreshCw, size: 16),
                        ),
                        if (tab == AccessTab.users && member == null)
                          FilledButton.icon(
                            onPressed: report == null || busy
                                ? null
                                : () => editor(),
                            icon: const Icon(LucideIcons.userPlus, size: 17),
                            label: Text(context.tr('Add user')),
                          ),
                      ],
                    ),
                  ]),
                  gap,
                  Panel(
                    padding: const EdgeInsets.all(6),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final t in AccessTab.values)
                          Semantics(
                            selected: t == tab,
                            child: TextButton.icon(
                              key: ValueKey(t),
                              onPressed: () => show(t),
                              style: TextButton.styleFrom(
                                backgroundColor: t == tab
                                    ? colors.primaryContainer
                                    : Colors.transparent,
                                foregroundColor: t == tab
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: Icon(t.icon, size: 16),
                              label: Text(context.tr(t.label)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  gap,
                  if (error != null) ...[
                    Panel(
                      child: _bar([
                        Semantics(
                          liveRegion: true,
                          child: Text(context.tr(error!)),
                        ),
                        TextButton(
                          onPressed: load,
                          child: Text(context.tr('Retry')),
                        ),
                      ]),
                    ),
                    gap,
                  ],
                  if (busy || (loading && !initial)) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        context.tr(busy ? 'Saving…' : 'Refreshing accounts…'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    gap,
                  ],
                  LoadingRegion(
                    loading: initial,
                    label: 'Loading users…',
                    placeholder: const Column(
                      children: [
                        Panel(child: SkeletonRows(count: 2, icons: true)),
                        gap,
                        Panel(
                          child: SkeletonRows(
                            count: 5,
                            icons: true,
                            rowHeight: 70,
                          ),
                        ),
                      ],
                    ),
                    child: report == null
                        ? const SizedBox.shrink()
                        : switch (tab) {
                            AccessTab.users =>
                              member == null
                                  ? _MemberList(this, report)
                                  : _Details(this, report, member),
                            AccessTab.roles => _Roles(this, report),
                            AccessTab.sessions => _Sessions(this, report),
                            AccessTab.audit => _Audit(this, report),
                          },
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

Widget _bar(List<Widget> children) => Wrap(
  alignment: WrapAlignment.spaceBetween,
  crossAxisAlignment: WrapCrossAlignment.center,
  spacing: 12,
  runSpacing: 8,
  children: children,
);

class _Search extends StatefulWidget {
  const _Search(this.label, this.query, this.changed);
  final String label, query;
  final ValueChanged<String> changed;
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  late final input = TextEditingController(text: widget.query);
  @override
  void didUpdateWidget(_Search old) {
    super.didUpdateWidget(old);
    if (widget.query != input.text) input.text = widget.query;
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 280,
    child: TextField(
      controller: input,
      onChanged: widget.changed,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        isDense: true,
        hintText: context.tr(widget.label),
        prefixIcon: const Icon(LucideIcons.search, size: 17),
        suffixIcon: widget.query.isEmpty
            ? null
            : IconButton(
                tooltip: context.tr('Clear search'),
                icon: const Icon(LucideIcons.x, size: 15),
                onPressed: () => widget.changed(''),
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );
}

Widget _empty(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.all(26),
  child: Text(
    context.tr(text),
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodyMedium,
  ),
);

Widget _split(Widget first, Widget second) => LayoutBuilder(
  builder: (context, b) =>
      b.maxWidth < 860 * MediaQuery.textScalerOf(context).scale(1)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, gap, second],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 16),
            Expanded(child: second),
          ],
        ),
);
