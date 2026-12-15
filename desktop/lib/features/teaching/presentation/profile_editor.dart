import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction, gap;
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/teaching_session.dart';
import '../domain/teaching_profile.dart';
import 'classroom_fields.dart';
import 'priority_view.dart';
import 'profile_draft.dart';

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({
    super.key,
    required this.session,
    required this.book,
    required this.source,
    required this.duplicate,
    required this.initialTab,
    required this.locations,
    this.onApply,
  });
  final TeachingSession session;
  final TeachingBook book;
  final TeachingProfile? source;
  final bool duplicate;
  final int initialTab;
  final Set<String> locations;
  final ValueChanged<TeachingProfile>? onApply;
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  late int tab = widget.initialTab;
  late ProfileDraft draft;
  bool ready = false, dirty = false, saving = false, attempted = false;
  String? failure;
  int revision = 0;
  final scroll = ScrollController();
  bool get temporary => widget.onApply != null;
  bool get creating =>
      widget.duplicate ||
      widget.source == null ||
      widget.source!.id == widget.book.nextId;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!ready) _initializeDraft();
  }

  void _initializeDraft() {
    ready = true;
    final id = widget.book.nextId;
    final base = widget.source ?? TeachingProfile(id: id, name: '');
    var name = base.name;
    if (widget.duplicate) {
      final short = String.fromCharCodes(name.runes.take(22));
      final copy = context.tr('Copy of {0}', {'0': short});
      name = copy;
      int i = 2;
      while (widget.book.duplicateName(name, id)) {
        name = '$copy ${i++}';
      }
    }
    draft = ProfileDraft(
      base,
      context.display,
      id: creating && !temporary ? id : base.id,
      name: name,
    );
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void _changed() => setState(() {
    dirty = true;
    failure = null;
  });
  void _switch(int next) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => tab = next);
  }

  Future<void> _cancel() async {
    if (saving) return;
    if (dirty &&
        !await confirmAction(
          context,
          'Discard changes?',
          'Your unsaved changes will be lost.',
          'Discard',
        )) {
      return;
    }
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _save() async {
    if (saving) return;
    final badComfort =
        (!temporary && draft.nameError(widget.book) != null) ||
        Target.values.any((t) => !t.whole && draft.error(t) != null);
    final badClass =
        Target.values.any((t) => t.whole && draft.error(t) != null) ||
        draft.startsAt != null &&
            !draft.startsAt!.isAfter(widget.session.clock());
    if (temporary &&
        (draft.startsAt == null ||
            draft.startsAt!
                .subtract(Duration(minutes: draft.setup))
                .isBefore(widget.session.clock()))) {
      setState(() => failure = 'Select a future period including setup time.');
      _switch(1);
      return;
    }
    if (badComfort || badClass) {
      setState(() {
        attempted = true;
        failure = 'Check the highlighted fields.';
      });
      _switch(badComfort ? 0 : 1);
      return;
    }
    if (temporary) {
      widget.onApply!(draft.build());
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      saving = true;
      failure = null;
    });
    try {
      await widget.session.save(widget.book.put(draft.build()));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          failure = e is AccessFailure
              ? e.message
              : 'Couldn’t save preferences. Try again.';
        });
      }
    }
  }

  Future<void> _restore() async {
    if (!await confirmAction(
      context,
      'Restore all preferences?',
      'Keep the name and description. Reset comfort, classroom and importance settings in this draft.',
      'Restore defaults',
      destructive: false,
    )) {
      return;
    }
    if (!mounted) return;
    draft.resetAll();
    revision++;
    _changed();
    _switch(0);
  }

  InputDecoration _decoration(String label, {String? error, String? unit}) =>
      InputDecoration(
        labelText: context.tr(label),
        border: const OutlineInputBorder(),
        errorText: error == null ? null : context.tr(error),
        errorMaxLines: 3,
        suffixText: unit,
        isDense: true,
      );

  Widget _number(Target target) => TextFormField(
    key: ValueKey('target-${target.name}'),
    initialValue: draft.inputs[target],
    keyboardType: TextInputType.numberWithOptions(decimal: !target.whole),
    decoration: _decoration(
      target.label,
      error: draft.error(target),
      unit: draft.unit(target),
    ),
    onChanged: (v) {
      draft.inputs[target] = v;
      _changed();
    },
  );

  Widget _comfort() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!temporary) ...[
          TextFormField(
            key: const ValueKey('teaching-name'),
            initialValue: draft.name,
            autofocus: creating && draft.name.isEmpty,
            maxLength: 60,
            decoration: _decoration(
              'Profile name',
              error: attempted || dirty ? draft.nameError(widget.book) : null,
            ),
            onChanged: (v) {
              draft.name = v;
              _changed();
            },
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey('teaching-description'),
            initialValue: draft.description,
            maxLength: 240,
            maxLines: 2,
            decoration: _decoration('Description (optional)'),
            onChanged: (v) {
              draft.description = v;
              _changed();
            },
          ),
        ],
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.tr('Comfort targets'),
              style: theme.textTheme.titleMedium,
            ),
            TextButton(
              onPressed: () {
                draft.resetComfort();
                revision++;
                _changed();
              },
              child: Text(context.tr('Reset comfort')),
            ),
          ],
        ),
        Text(
          context.tr(
            'Personal targets never change safety rules or room thresholds.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        gap,
        LayoutBuilder(
          builder: (context, bounds) {
            final width = bounds.maxWidth;
            final columns =
                width >= 530 * MediaQuery.textScalerOf(context).scale(1)
                ? 2
                : 1;
            return Wrap(
              spacing: 14,
              runSpacing: 16,
              children: [
                for (final t in Target.values.where((t) => !t.whole))
                  SizedBox(
                    width: (width - 14 * (columns - 1)) / columns,
                    child: _number(t),
                  ),
              ],
            );
          },
        ),
        gap,
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(context.tr('Flexibility'), style: theme.textTheme.titleSmall),
            ChoiceButton<Flexibility>(
              hint: context.tr('Flexibility'),
              icon: LucideIcons.slidersHorizontal,
              label: context.tr(draft.flexibility.label),
              selected: draft.flexibility,
              choices: {
                for (final f in Flexibility.values) f: context.tr(f.label),
              },
              onSelect: (f) {
                draft.flexibility = f!;
                _changed();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _priorities() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.tr('Which matters more for this activity?'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 6),
      Text(
        context.tr(
          'Choose the more important condition in each pair and how strongly you prefer it. Longer bars mean more influence.',
        ),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () {
            draft.choices.clear();
            _changed();
          },
          icon: const Icon(LucideIcons.rotateCcw, size: 15),
          label: Text(context.tr('Reset to equal importance')),
        ),
      ),
      ComparisonEditor(draft.choices, (pair, v) {
        draft.choices[pair] = v;
        _changed();
      }),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const tabs = ['Comfort', 'Classroom', 'Importance'];
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.tr(
                temporary
                    ? 'Adjust this request'
                    : widget.duplicate
                    ? 'Duplicate profile'
                    : creating
                    ? 'New teaching profile'
                    : 'Edit teaching profile',
              ),
              style: theme.textTheme.titleLarge,
            ),
            if (dirty)
              Text(
                context.tr('Unsaved changes'),
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (i, label) in tabs.indexed)
              ChoiceChip(
                label: Text(context.tr(label)),
                showCheckmark: false,
                selected: tab == i,
                onSelected: (_) => _switch(i),
              ),
          ],
        ),
        gap,
      ],
    );
    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        if (failure != null)
          Semantics(
            liveRegion: true,
            child: Text(
              context.tr(failure!),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
          spacing: 6,
          children: [
            TextButton(
              onPressed: temporary
                  ? () {
                      _initializeDraft();
                      revision++;
                      _changed();
                    }
                  : _restore,
              child: Text(
                context.tr(temporary ? 'Undo changes' : 'Restore defaults'),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton(
                  onPressed: _cancel,
                  child: Text(context.tr('Cancel')),
                ),
                FilledButton(
                  key: const ValueKey('save-teaching'),
                  onPressed: saving ? null : _save,
                  child: Text(
                    context.tr(
                      temporary
                          ? 'Apply to request'
                          : saving
                          ? 'Saving…'
                          : 'Save profile',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    final content = KeyedSubtree(
      key: ValueKey((revision, tab)),
      child: switch (tab) {
        0 => _comfort(),
        1 => ClassroomFields(
          draft,
          locations: widget.locations,
          changed: _changed,
          number: _number,
          clock: widget.session.clock,
          request: temporary,
        ),
        _ => _priorities(),
      },
    );
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (popped, result) {
        if (!popped) _cancel();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _cancel,
          const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
        },
        child: FocusScope(
          autofocus: true,
          child: Dialog(
            insetPadding: const EdgeInsets.all(14),
            backgroundColor: theme.colorScheme.surface,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 868, maxHeight: 750),
              child: AbsorbPointer(
                absorbing: saving,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final scale = MediaQuery.textScalerOf(context).scale(1);
                      final compact =
                          bounds.maxHeight < 420 * scale ||
                          bounds.maxWidth < 460 * scale;
                      final body = SingleChildScrollView(
                        controller: scroll,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (compact) header,
                            const SizedBox(height: 8),
                            content,
                            gap,
                            if (compact) footer,
                          ],
                        ),
                      );
                      return compact
                          ? body
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                header,
                                Expanded(child: body),
                                footer,
                              ],
                            );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
