import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../settings_scope.dart';

class GroupCard extends StatelessWidget {
  const GroupCard(this.title, this.children, {super.key, this.description});
  final String title;
  final List<Widget> children;
  final String? description;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelTitle(context.tr(title)),
        if (description != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              context.tr(description!),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        const SizedBox(height: 6),
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: child,
          ),
        ],
      ],
    ),
  );
}

class SettingRow extends StatelessWidget {
  const SettingRow(this.label, this.control, {super.key, this.note});
  final String label;
  final String? note;
  final Widget control;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr(label), style: theme.textTheme.titleSmall),
        if (note != null) ...[
          const SizedBox(height: 3),
          Text(
            context.tr(note!),
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final narrow =
            bounds.maxWidth <
            390 * MediaQuery.textScalerOf(context).scale(14) / 14;
        if (narrow && control is! Switch) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [text, const SizedBox(height: 8), control],
          );
        }
        return Row(
          children: [
            Expanded(child: text),
            const SizedBox(width: 16),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: bounds.maxWidth * .52),
              child: control,
            ),
          ],
        );
      },
    );
  }
}

class Toggle extends StatelessWidget {
  const Toggle(
    this.label,
    this.option, {
    super.key,
    this.note,
    this.enabled = true,
  });
  final String label;
  final Setting<bool> option;
  final bool enabled;
  final String? note;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SettingRow(
      label,
      Switch.adaptive(
        key: ValueKey(option.id),
        value: context.prefs.get(option),
        activeTrackColor: Theme.of(context).colorScheme.primary,
        onChanged: enabled
            ? (value) => context.settings.set(option, value)
            : null,
      ),
      note: note,
    ),
  );
}

class Pick<T extends Object> extends StatelessWidget {
  const Pick(
    this.label,
    this.option,
    this.labels, {
    super.key,
    this.note,
    this.icon = LucideIcons.slidersHorizontal,
  });
  final String label;
  final Setting<T> option;
  final Map<T, String> labels;
  final IconData icon;
  final String? note;
  @override
  Widget build(BuildContext context) {
    final value = context.prefs.get(option);
    final choices = labels.map(
      (key, label) => MapEntry(key, context.tr(label)),
    );
    return SettingRow(
      label,
      ChoiceButton<T>(
        key: ValueKey(option.id),
        hint: context.tr(label),
        icon: icon,
        label: choices[value] ?? context.tr('Room unavailable'),
        choices: choices,
        selected: value,
        onSelect: (v) => context.settings.set(option, v!),
      ),
      note: note,
    );
  }
}

/// Explicit commit keeps invalid and unfinished text out of persisted settings.
class TextPreference extends StatefulWidget {
  const TextPreference(
    this.label,
    this.option,
    this.invalid, {
    super.key,
    this.hint,
    this.onDirty,
  });
  final String label, invalid;
  final Setting<String> option;
  final String? hint;
  final ValueChanged<bool>? onDirty;
  @override
  State<TextPreference> createState() => _TextPreferenceState();
}

class _TextPreferenceState extends State<TextPreference> {
  late final _entry = TextEditingController();
  String? _last;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final value = context.prefs.get(widget.option);
    if (_last != value) _entry.text = value;
    _last = value;
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _entry.text.trim();
    final valid = widget.option.accepts(text);
    void save() {
      if (valid && text != _last) context.settings.set(widget.option, text);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(widget.label),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _entry,
                key: ValueKey(widget.option.id),
                onChanged: (value) {
                  setState(() {});
                  widget.onDirty?.call(value.trim() != _last);
                },
                onSubmitted: (_) => save(),
                style: Theme.of(context).textTheme.bodyMedium,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.hint,
                  errorMaxLines: 4,
                  errorText: valid ? null : context.tr(widget.invalid),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: valid && text != _last ? save : null,
              child: Text(context.tr('Apply')),
            ),
          ],
        ),
      ],
    );
  }
}

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String message,
  String action, {
  bool destructive = true,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.tr(title)),
        content: Text(context.tr(message)),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: destructive
                  ? Theme.of(context).colorScheme.error
                  : null,
            ),
            child: Text(context.tr(action)),
          ),
        ],
      ),
    ) ??
    false;

void feedback(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: (MediaQuery.sizeOf(context).width - 32).clamp(0, 360),
        content: Text(context.tr(message)),
      ),
    );
}

const gap = SizedBox(height: 16);
