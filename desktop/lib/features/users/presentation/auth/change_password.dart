import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show feedback;
import 'package:roomsense/shared/presentation/strings.dart';

import '../../domain/authentication.dart';
import '../profile_controller.dart';
import 'fields.dart';

Future<void> changePassword(BuildContext context) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _ChangePassword(),
  );
  if (saved == true && context.mounted) feedback(context, 'Password changed');
}

class _ChangePassword extends StatefulWidget {
  const _ChangePassword();
  @override
  State<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<_ChangePassword> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _validate = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final profile = ProfileScope.of(context);
    if (profile.busy) return;
    setState(() => _validate = true);
    if (_current.text.isEmpty ||
        !PasswordPolicy.accepts(_new.text) ||
        _new.text != _confirm.text) {
      return;
    }
    final ok = await profile.change(
      ProfileEvent.password,
      current: _current.text,
      password: _new.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(
        () => _error =
            profile.failure?.message ??
            'Couldn’t save account changes. Try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ProfileScope.of(context).busy;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text(context.tr('Change password')),
        scrollable: true,
        content: SizedBox(
          width: 390,
          child: ListenableBuilder(
            listenable: Listenable.merge([_current, _new, _confirm]),
            builder: (_, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr(
                    'Use a sample password. Changing it turns off automatic sign-in on the next launch.',
                  ),
                ),
                const SizedBox(height: 20),
                AccessField(
                  'Current password',
                  _current,
                  key: const ValueKey('current-password'),
                  password: true,
                  icon: LucideIcons.keyRound,
                  autofocus: true,
                  enabled: !busy,
                  error: _validate && _current.text.isEmpty
                      ? 'Enter your password.'
                      : null,
                ),
                const SizedBox(height: 18),
                NewPasswordFields(
                  password: _new,
                  confirm: _confirm,
                  submit: _submit,
                  validating: _validate,
                  enabled: !busy,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  AccessNotice(_error!, error: true),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: busy ? null : _submit,
            child: Text(context.tr(busy ? 'Saving…' : 'Save password')),
          ),
        ],
      ),
    );
  }
}
