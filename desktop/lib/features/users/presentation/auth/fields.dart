import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../../domain/authentication.dart';

class AccessField extends StatefulWidget {
  const AccessField(
    this.label,
    this.controller, {
    super.key,
    this.icon,
    this.password = false,
    this.hint,
    this.error,
    this.onSubmit,
    this.enabled = true,
    this.autofocus = false,
    this.email = false,
  });
  final String label;
  final TextEditingController controller;
  final String? hint, error;
  final IconData? icon;
  final bool password, enabled, autofocus, email;
  final VoidCallback? onSubmit;

  @override
  State<AccessField> createState() => _AccessFieldState();
}

class _AccessFieldState extends State<AccessField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = context.tr(widget.label);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: MediaQuery.highContrastOf(context)
            ? colors.outline
            : Color.lerp(colors.outlineVariant, colors.outline, .23)!,
      ),
    );
    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      keyboardType: widget.email ? TextInputType.emailAddress : null,
      obscureText: widget.password && !_visible,
      autocorrect: false,
      enableSuggestions: !widget.password,
      enableIMEPersonalizedLearning: !widget.password,
      textInputAction: widget.onSubmit == null
          ? TextInputAction.next
          : TextInputAction.done,
      onSubmitted: widget.onSubmit == null ? null : (_) => widget.onSubmit!(),
      style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: theme.textTheme.bodyMedium,
        hintText: widget.hint,
        errorText: widget.error == null ? null : context.tr(widget.error!),
        errorMaxLines: 5,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 17,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 1.6),
        ),
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 18),
        suffixIcon: !widget.password
            ? null
            : IconButton(
                tooltip: context.tr(
                  _visible ? 'Hide password' : 'Show password',
                ),
                onPressed: widget.enabled
                    ? () => setState(() => _visible = !_visible)
                    : null,
                icon: Icon(
                  _visible ? LucideIcons.eyeOff : LucideIcons.eye,
                  size: 18,
                ),
              ),
      ),
    );
  }
}

class NewPasswordFields extends StatelessWidget {
  const NewPasswordFields({
    super.key,
    required this.password,
    required this.confirm,
    required this.submit,
    required this.validating,
    required this.enabled,
    this.registration = false,
  });

  final TextEditingController password, confirm;
  final VoidCallback submit;
  final bool validating, enabled, registration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final score = PasswordPolicy.strength(password.text);
    final strength = ['Strength', 'Weak', 'Good', 'Strong'][score];
    final ink = [
      colors.outline,
      colors.error,
      colors.primary,
      colors.brightness == Brightness.dark
          ? const Color(0xff60d9b8)
          : const Color(0xff007759),
    ][score];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccessField(
          registration ? 'Password' : 'New password',
          password,
          key: const ValueKey('new-password'),
          icon: LucideIcons.lockKeyhole,
          password: true,
          enabled: enabled,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Container(
                  height: 4,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    color: i < score ? ink : colors.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            const SizedBox(width: 6),
            Text(
              context.tr(strength),
              style: theme.textTheme.labelMedium?.copyWith(color: ink),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          context.tr(AuthFailure.password.message),
          style: theme.textTheme.bodySmall?.copyWith(
            color: validating && score < 2
                ? colors.error
                : colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        AccessField(
          'Confirm password',
          confirm,
          key: const ValueKey('confirm-password'),
          icon: LucideIcons.lockKeyhole,
          password: true,
          enabled: enabled,
          error:
              (validating || confirm.text.isNotEmpty) &&
                  (confirm.text.isEmpty || confirm.text != password.text)
              ? 'Passwords do not match.'
              : null,
          onSubmit: submit,
        ),
      ],
    );
  }
}

class AccessNotice extends StatelessWidget {
  const AccessNotice(this.message, {super.key, this.error = false});
  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = error ? colors.error : colors.primary;
    return Semantics(
      liveRegion: true,
      child: Container(
        decoration: BoxDecoration(
          color: ink.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(
              error ? LucideIcons.circleAlert : LucideIcons.info,
              color: ink,
              size: 17,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.tr(message),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
