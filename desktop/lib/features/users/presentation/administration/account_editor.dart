part of '../users_page.dart';

class _AccountEditor extends StatefulWidget {
  const _AccountEditor(this.source, this.member);
  final SessionAccess source;
  final Member? member;
  @override
  State<_AccountEditor> createState() => _EditorState();
}

class _EditorState extends State<_AccountEditor> {
  late final original = widget.member?.info;
  late final first = TextEditingController(text: original?.first);
  late final last = TextEditingController(text: original?.last);
  late final email = TextEditingController(text: original?.email);
  late final username = TextEditingController(text: original?.username);
  AppRole role = AppRole.viewer;
  bool saving = false, submitted = false;
  String? error;
  final changed = <ProfileField>{};
  @override
  void dispose() {
    for (final c in [first, last, email, username]) {
      c.dispose();
    }
    super.dispose();
  }

  PersonalInfo get value => (
    first: first.text.trim(),
    last: last.text.trim(),
    email: email.text.trim().toLowerCase(),
    username: username.text.trim(),
    bio: '',
    photo: null,
  );

  Future<void> save() async {
    if (saving) return;
    final info = value;
    if (info.errors.isNotEmpty) {
      setState(() => submitted = true);
      return;
    }
    final account = widget.member;
    if (account == null && role == AppRole.administrator ||
        account != null && info.email != account.info.email) {
      if (!await confirmAction(
            context,
            account == null
                ? 'Grant administrator access?'
                : 'Change sign-in email?',
            context.tr(
              account == null
                  ? 'Give {0} full control of this workspace?'
                  : 'Use {0} for future sign-ins and password recovery?',
              {'0': info.email},
            ),
            account == null ? 'Grant access' : 'Change email',
          ) ||
          !mounted) {
        return;
      }
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (account == null) {
        await widget.source.createUser(info, role);
      } else {
        await widget.source.editUser(account.id, info);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = _failure(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final creating = original == null;
    final errors = value.errors;
    Widget field(ProfileField key, TextEditingController c, String label) {
      final problem = errors[key];
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: TextField(
          key: ValueKey('admin-${key.name}'),
          controller: c,
          enabled: !saving,
          keyboardType: key == ProfileField.email
              ? TextInputType.emailAddress
              : TextInputType.text,
          textInputAction: key == ProfileField.email
              ? TextInputAction.done
              : TextInputAction.next,
          autofocus: key == ProfileField.first,
          onChanged: (_) => setState(() {
            changed.add(key);
            error = null;
          }),
          onSubmitted: key == ProfileField.email ? (_) => save() : null,
          decoration: InputDecoration(
            labelText: context.tr(label),
            border: const OutlineInputBorder(),
            errorMaxLines: 4,
            errorText: (submitted || changed.contains(key)) && problem != null
                ? context.tr(problem)
                : null,
          ),
        ),
      );
    }

    return PopScope(
      canPop: !saving,
      child: AlertDialog(
        insetPadding: const EdgeInsets.all(14),
        scrollable: true,
        title: Text(context.tr(creating ? 'Add user' : 'Edit account')),
        content: SizedBox(
          width: 416,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  creating
                      ? 'The user sets their password through Forgot password on the sign-in screen.'
                      : 'Changes also update this user’s profile and sign-in information.',
                ),
                style: theme.textTheme.bodyMedium,
              ),
              field(ProfileField.first, first, 'First name'),
              field(ProfileField.last, last, 'Last name'),
              field(ProfileField.username, username, 'Username'),
              field(ProfileField.email, email, 'Email address'),
              if (creating) ...[
                gap,
                _bar([
                  Text(context.tr('Role'), style: theme.textTheme.titleSmall),
                  IgnorePointer(
                    ignoring: saving,
                    child: _rolePicker(
                      context,
                      role,
                      (v) => setState(() => role = v),
                    ),
                  ),
                ]),
              ],
              if (error != null) ...[
                gap,
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(error!),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(
              context.tr(
                saving
                    ? 'Saving…'
                    : creating
                    ? 'Create user'
                    : 'Save changes',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _rolePicker(
  BuildContext context,
  AppRole current,
  ValueChanged<AppRole> pick,
) => ChoiceButton<AppRole>(
  label: context.tr(current.label),
  hint: context.tr('Assign role'),
  icon: LucideIcons.shield,
  selected: current,
  choices: {for (final role in AppRole.values) role: context.tr(role.label)},
  onSelect: (role) {
    if (role != null && role != current) pick(role);
  },
);
