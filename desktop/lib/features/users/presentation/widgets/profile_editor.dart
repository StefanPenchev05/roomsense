import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction, feedback;
import 'package:roomsense/shared/presentation/strings.dart';

import '../../infrastructure/profile_photo.dart';
import '../profile_controller.dart';
import '../profile_summary.dart';

Future<void> editProfile(BuildContext context) async {
  final original = ProfileScope.of(context).data!.info;
  final alias = context.prefs.get(Pref.name);
  final message = await showDialog<String>(
    context: context,
    builder: (_) => _Editor(original, alias),
  );
  if (context.mounted && message != null) feedback(context, message);
}

class _Editor extends StatefulWidget {
  const _Editor(this.original, this.alias);
  final PersonalInfo original;
  final String alias;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final _entries = {
    ProfileField.first: TextEditingController(text: widget.original.first),
    ProfileField.last: TextEditingController(text: widget.original.last),
    ProfileField.username: TextEditingController(
      text: widget.original.username,
    ),
    ProfileField.email: TextEditingController(text: widget.original.email),
    ProfileField.bio: TextEditingController(text: widget.original.bio),
  };
  late final _alias = TextEditingController(text: widget.alias);
  late Uint8List? _photo = widget.original.photo;
  String? _error;
  bool _saving = false;
  bool _validating = false;
  bool _confirming = false;

  PersonalInfo get _draft => (
    first: _entries[ProfileField.first]!.text.trim(),
    last: _entries[ProfileField.last]!.text.trim(),
    username: _entries[ProfileField.username]!.text.trim(),
    email: _entries[ProfileField.email]!.text.trim(),
    bio: _entries[ProfileField.bio]!.text.trim(),
    photo: _photo,
  );
  bool get _dirty =>
      _draft != widget.original || _alias.text.trim() != widget.alias;

  @override
  void dispose() {
    for (final controller in _entries.values) {
      controller.dispose();
    }
    _alias.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_saving || _confirming) return;
    _confirming = true;
    final discard =
        !_dirty ||
        await confirmAction(
          context,
          'Discard changes?',
          'Your unsaved profile changes will be lost.',
          'Discard',
        );
    _confirming = false;
    if (mounted && discard) Navigator.of(context).pop();
  }

  Future<void> _pick() async {
    try {
      final bytes = await chooseProfilePhoto();
      if (bytes != null && mounted) {
        setState(() {
          _photo = bytes;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Couldn’t load the picture. Choose a PNG or JPEG up to 8 MB.',
        );
      }
    }
  }

  Future<void> _save() async {
    if (_saving || !_dirty) return;
    final draft = _draft;
    final alias = _alias.text.trim();
    if (draft.errors.isNotEmpty || !Pref.name.accepts(alias)) {
      setState(() => _validating = true);
      return;
    }
    final profile = ProfileScope.of(context);
    final settings = context.settings;
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await profile.change(ProfileEvent.updated, info: draft);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _saving = false;
        _error =
            profile.failure?.message ??
            'Couldn’t save your profile. Your edits are still here. Try again.';
      });
      return;
    }
    final nameChanged = alias != widget.alias;
    if (nameChanged) {
      settings.set(Pref.name, alias);
      await settings.saved;
    }
    if (!mounted) return;
    Navigator.of(context).pop(
      nameChanged && settings.state == SaveState.failed
          ? 'Profile saved. The display name could only be changed for this session.'
          : 'Profile saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft = _draft;
    final errors = draft.errors;
    final alias = _alias.text.trim();
    final selected = _photo != null;
    Widget field(String label, ProfileField? key, {String? hint}) {
      final error = key == null
          ? (Pref.name.accepts(alias) ? null : 'Use up to 48 characters.')
          : errors[key];
      return TextField(
        key: ValueKey('profile-${key?.name ?? 'alias'}'),
        controller: key == null ? _alias : _entries[key],
        enabled: !_saving,
        onChanged: (_) => setState(() => _error = null),
        keyboardType: key == ProfileField.email
            ? TextInputType.emailAddress
            : null,
        textInputAction: key == ProfileField.bio
            ? TextInputAction.newline
            : TextInputAction.next,
        maxLines: key == ProfileField.bio ? 3 : 1,
        style: theme.textTheme.bodyMedium,
        decoration: InputDecoration(
          labelText: context.tr(label),
          hintText: hint,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          labelStyle: theme.textTheme.titleSmall,
          errorText: _validating && error != null ? context.tr(error) : null,
          errorMaxLines: 4,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }

    const gap = SizedBox(height: 20);
    return PopScope<String>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 580),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('Edit profile'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Close'),
                    onPressed: _saving ? null : _cancel,
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ProfileAvatar(
                            draft,
                            radius: 34,
                            previewName: alias.isEmpty ? draft.fullName : alias,
                          ),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _pick,
                            icon: const Icon(LucideIcons.camera, size: 16),
                            label: Text(
                              context.tr(
                                selected ? 'Change picture' : 'Add picture',
                              ),
                            ),
                          ),
                          if (selected)
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => setState(() {
                                      _photo = null;
                                      _error = null;
                                    }),
                              child: Text(context.tr('Remove picture')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'PNG or JPEG, up to 8 MB. Saved on this computer.',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      LayoutBuilder(
                        builder: (context, bounds) {
                          final first = field('First name', ProfileField.first);
                          final last = field('Last name', ProfileField.last);
                          if (bounds.maxWidth <
                              360 *
                                  MediaQuery.textScalerOf(context).scale(14) /
                                  14) {
                            return Column(children: [first, gap, last]);
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: first),
                              const SizedBox(width: 16),
                              Expanded(child: last),
                            ],
                          );
                        },
                      ),
                      gap,
                      field('Display name', null, hint: draft.fullName),
                      gap,
                      field('Username', ProfileField.username),
                      gap,
                      field('Email address', ProfileField.email),
                      gap,
                      field(
                        'About me (optional)',
                        ProfileField.bio,
                        hint: context.tr('Up to 280 characters'),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(_error!),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 6,
                children: [
                  TextButton(
                    onPressed: _saving ? null : _cancel,
                    child: Text(context.tr('Cancel')),
                  ),
                  FilledButton(
                    onPressed: _saving || !_dirty ? null : _save,
                    child: Text(
                      context.tr(_saving ? 'Saving…' : 'Save changes'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
