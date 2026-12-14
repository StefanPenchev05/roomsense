import 'dart:async';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../../domain/account.dart';
import '../../domain/authentication.dart';
import '../../infrastructure/simulated_authentication.dart';
import 'access_layout.dart';
import 'fields.dart';

enum _Step {
  login('Welcome back', 'Sign in to your RoomSense workspace.', 'Sign in'),
  register(
    'Create account',
    'Use sample details for this local simulation.',
    'Create account',
  ),
  recover(
    'Forgot password?',
    'Enter your email to request a password reset link.',
    'Request reset link',
  ),
  inbox(
    'Check your email',
    'If an account exists for this address, we’ve requested a reset link.',
    'Open demo link',
  ),
  reset(
    'Reset password',
    'Choose a new password for your account.',
    'Reset password',
  );

  const _Step(this.title, this.subtitle, this.action);
  final String title, subtitle, action;
}

class AccessPage extends StatefulWidget {
  const AccessPage({
    super.key,
    required this.authentication,
    required this.onSignedIn,
    this.notice,
  });
  final AuthenticationRepository authentication;
  final ValueChanged<AuthSession> onSignedIn;
  final String? notice;

  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _scroll = ScrollController();
  _Step _step = _Step.login;
  bool _remember = false;
  bool _validating = false;
  bool _busy = false;
  String? _error;
  late String? _notice = widget.notice;
  String? _link;
  Timer? _timer;
  int _remaining = 0;
  List<String> _demos = const [];

  @override
  void initState() {
    super.initState();
    _refreshDemos();
    for (final field in [_first, _last, _email, _password, _confirm]) {
      field.addListener(_clearError);
    }
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _refreshDemos() async {
    final source = _auth;
    if (source is! SimulatedAuthentication) return;
    try {
      final presets = await source.demoAccounts();
      if (mounted) setState(() => _demos = presets);
    } on AuthFailure {
      // The form still allows a retry when local storage is unavailable.
    }
  }

  AuthenticationRepository get _auth => widget.authentication;
  bool get _offline =>
      _auth is SimulatedAuthentication &&
      !(_auth as SimulatedAuthentication).available;

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    for (final field in [_first, _last, _email, _password, _confirm]) {
      field.dispose();
    }
    super.dispose();
  }

  void _go(_Step step, {String? notice}) {
    FocusScope.of(context).unfocus();
    if (step != _Step.inbox) _timer?.cancel();
    _password.clear();
    _confirm.clear();
    _first.clear();
    _last.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _step = step;
      _notice = notice;
      _error = null;
      _validating = false;
    });
  }

  void _fill(int index) {
    _go(_Step.login);
    _email.text = _demos[index];
    _password.text = demoPassword;
  }

  Map<ProfileField, String> get _errors =>
      identityErrors(_first.text.trim(), _last.text.trim(), _email.text.trim());

  bool get _valid => switch (_step) {
    _Step.login => validEmail(_email.text.trim()) && _password.text.isNotEmpty,
    _Step.register => _errors.isEmpty && _validPassword,
    _Step.recover => validEmail(_email.text.trim()),
    _Step.inbox => true,
    _Step.reset => _validPassword,
  };

  bool get _validPassword =>
      PasswordPolicy.accepts(_password.text) && _password.text == _confirm.text;

  Future<void> _perform(Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      await task();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      if ([
        AuthFailure.invalidLink,
        AuthFailure.expiredLink,
        AuthFailure.usedLink,
      ].contains(failure)) {
        _go(_Step.recover);
      }
      setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = AuthFailure.unavailable.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() async {
    final request = await _auth.requestRecovery(_email.text);
    if (!mounted) return;
    final resent = _step == _Step.inbox;
    _link = request.demoLink;
    _go(_Step.inbox, notice: resent ? 'Another link was requested.' : null);
    _timer?.cancel();
    final source = _auth;
    final now = source is SimulatedAuthentication ? source.clock : DateTime.now;
    void update() {
      final seconds = (request.resendAt.difference(now()).inMilliseconds / 1000)
          .ceil();
      setState(() => _remaining = seconds.clamp(0, 30));
      if (_remaining == 0) _timer?.cancel();
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) => update());
    update();
  }

  Future<void> _openLink(String link) async {
    await _auth.validateLink(link);
    if (mounted) _go(_Step.reset);
  }

  void _submit() {
    if (_busy) return;
    setState(() => _validating = true);
    if (!_valid) return;
    _perform(() async {
      switch (_step) {
        case _Step.login:
          final session = await _auth.signIn(
            _email.text,
            _password.text,
            remember: _remember,
          );
          if (mounted) widget.onSignedIn(session);
        case _Step.register:
          await _auth.register(
            first: _first.text,
            last: _last.text,
            email: _email.text,
            password: _password.text,
          );
          if (mounted) {
            _go(_Step.login, notice: 'Account created. Sign in to continue.');
          }
        case _Step.recover:
          await _request();
        case _Step.inbox:
          await _openLink(_link!);
        case _Step.reset:
          await _auth.resetPassword(_link!, _password.text);
          await _refreshDemos();
          if (mounted) {
            _go(
              _Step.login,
              notice:
                  'Password reset complete. Sign in with your new password.',
            );
          }
      }
    });
  }

  Widget? _simulation(BuildContext context) {
    final source = _auth;
    if (source is! SimulatedAuthentication) return null;
    return PopupMenuButton<String>(
      enabled: !_busy,
      tooltip: context.tr('Simulation mode'),
      icon: Icon(_offline ? LucideIcons.cloudOff : LucideIcons.flaskConical),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'availability',
          child: Text(
            context.tr(
              _offline ? 'Restore authentication' : 'Simulate service outage',
            ),
          ),
        ),
        const PopupMenuDivider(),
        for (final (index, address) in _demos.indexed)
          PopupMenuItem(
            value: '$index',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(source.demoRole(address)),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(address, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        if (_link != null)
          PopupMenuItem(
            value: 'link',
            child: Text(context.tr('Reopen last demo link')),
          ),
        PopupMenuItem(
          value: 'invalid',
          child: Text(context.tr('Test invalid link')),
        ),
      ],
      onSelected: (choice) {
        switch (choice) {
          case 'availability':
            setState(() {
              source.available = !source.available;
              _error = null;
            });
          case 'link':
            _perform(() => _openLink(_link!));
          case 'invalid':
            _perform(() => _openLink('invalid'));
          default:
            _fill(int.parse(choice));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      if (_step != _Step.login && !_busy)
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _go(_Step.login),
    },
    child: AccessLayout(
      controller: _scroll,
      simulation: _simulation(context),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _first,
          _last,
          _email,
          _password,
          _confirm,
        ]),
        builder: (context, _) => _form(context),
      ),
    ),
  );

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final short = MediaQuery.heightOf(context) < 680;
    final gap = SizedBox(height: short ? 10 : 18);
    final login = _step == _Step.login;
    final registering = _step == _Step.register;
    final inbox = _step == _Step.inbox;
    final error = _offline ? AuthFailure.unavailable.message : _error;
    final errors = _errors;
    Widget name(ProfileField key, String label, TextEditingController field) =>
        AccessField(
          label,
          field,
          key: ValueKey('auth-${key.name}'),
          enabled: !_busy,
          autofocus: key == ProfileField.first,
          error: _validating || field.text.isNotEmpty ? errors[key] : null,
        );
    return Column(
      key: ValueKey(_step),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (inbox) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: CircleAvatar(
              radius: 25,
              backgroundColor: colors.primaryContainer,
              child: Icon(LucideIcons.mailCheck, color: colors.primary),
            ),
          ),
          gap,
        ],
        Semantics(
          header: true,
          child: Text(
            context.tr(_step.title),
            style: theme.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: 7),
        Text(context.tr(_step.subtitle), style: theme.textTheme.bodyMedium),
        SizedBox(height: short ? 15 : 25),
        if (_notice != null && error == null) ...[AccessNotice(_notice!), gap],
        if (registering) ...[
          LayoutBuilder(
            builder: (context, box) {
              final first = name(ProfileField.first, 'First name', _first);
              final last = name(ProfileField.last, 'Last name', _last);
              if (box.maxWidth <
                  335 * MediaQuery.textScalerOf(context).scale(1)) {
                return Column(children: [first, gap, last]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: first),
                  const SizedBox(width: 12),
                  Expanded(child: last),
                ],
              );
            },
          ),
          gap,
        ],
        if (!inbox && _step != _Step.reset) ...[
          AccessField(
            'Email address',
            _email,
            key: const ValueKey('auth-email'),
            email: true,
            enabled: !_busy,
            autofocus: !registering,
            icon: LucideIcons.mail,
            hint: context.tr('name@example.com'),
            error: _validating || _email.text.contains('@')
                ? errors[ProfileField.email]
                : null,
            onSubmit: _step == _Step.recover ? _submit : null,
          ),
          gap,
        ],
        if (login) ...[
          AccessField(
            'Password',
            _password,
            key: const ValueKey('auth-password'),
            icon: LucideIcons.lockKeyhole,
            password: true,
            enabled: !_busy,
            onSubmit: _submit,
            error: _validating && _password.text.isEmpty
                ? 'Enter your password.'
                : null,
          ),
          SizedBox(height: short ? 2 : 9),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Tooltip(
                message: context.tr(
                  'Stay signed in for 30 days on this computer.',
                ),
                child: MergeSemantics(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _busy
                        ? null
                        : () => setState(() => _remember = !_remember),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: _remember,
                          onChanged: _busy
                              ? null
                              : (value) => setState(() => _remember = value!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        Flexible(
                          child: Text(
                            context.tr('Remember me'),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : () => _go(_Step.recover),
                child: Text(context.tr('Forgot password?')),
              ),
            ],
          ),
          gap,
        ],
        if (registering || _step == _Step.reset) ...[
          NewPasswordFields(
            password: _password,
            confirm: _confirm,
            submit: _submit,
            validating: _validating,
            enabled: !_busy,
            registration: registering,
          ),
          gap,
        ],
        if (inbox && _link != null) ...[
          Text(context.tr('Demo email'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'No email was sent. This link works once for 15 minutes while RoomSense is open.',
            ),
            style: theme.textTheme.bodyMedium,
          ),
          gap,
        ],
        if (error != null) ...[AccessNotice(error, error: true), gap],
        if (!inbox || _link != null)
          FilledButton(
            key: const ValueKey('auth-submit'),
            onPressed: _busy || _offline ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: _busy
                ? SizedBox.square(
                    dimension: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: context.tr('Loading…'),
                    ),
                  )
                : Text(context.tr(_step.action), textAlign: TextAlign.center),
          ),
        if (inbox)
          TextButton(
            onPressed: _busy || _remaining > 0 || _offline
                ? null
                : () => _perform(_request),
            child: Text(
              _remaining > 0
                  ? context.tr('Resend in {seconds}s', {'seconds': _remaining})
                  : context.tr('Resend link'),
            ),
          ),
        if (!short) const SizedBox(height: 8),
        if (login) ...[
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.tr('New to RoomSense?'),
                style: theme.textTheme.bodyMedium,
              ),
              TextButton(
                onPressed: _busy ? null : () => _go(_Step.register),
                child: Text(context.tr('Create account')),
              ),
            ],
          ),
          if (_demos.isNotEmpty) ...[
            gap,
            _Demo(_demos.first, onTap: _busy ? null : () => _fill(0)),
          ],
        ] else
          TextButton.icon(
            onPressed: _busy ? null : () => _go(_Step.login),
            icon: const Icon(LucideIcons.arrowLeft, size: 15),
            label: Text(context.tr('Back to sign in')),
          ),
      ],
    );
  }
}

class _Demo extends StatelessWidget {
  const _Demo(this.email, {this.onTap});
  final String email;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.flaskConical,
                    size: 16,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('Demo account'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    context.tr('Fill in'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    LucideIcons.arrowUpRight,
                    size: 15,
                    color: colors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                '$email  ·  $demoPassword',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
