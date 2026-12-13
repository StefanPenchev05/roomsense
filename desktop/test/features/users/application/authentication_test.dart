import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/infrastructure/local_preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/local_auth_store.dart';
import 'package:roomsense/features/users/infrastructure/local_profile_store.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

void main() {
  const email = 'alex@example.org';
  const original = 'Test-only123';
  const replacement = 'Sample456';
  late Directory directory;
  late DateTime now;
  late SimulatedAuthentication auth;
  Future<Directory> location() async => directory;
  SimulatedAuthentication launch() => SimulatedAuthentication(
    clock: () => now,
    store: LocalAuthStore(directory: location),
    profiles: LocalProfileStore(directory: location),
    iterations: 3,
  );

  Future<void> register([String address = email, String password = original]) =>
      auth.register(
        first: 'Alex',
        last: 'Morgan',
        email: address,
        password: password,
      );

  Future<AuthSession> login([
    String password = original,
    bool remember = false,
  ]) => auth.signIn(email, password, remember: remember);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('roomsense-auth-');
    now = DateTime.utc(2026, 12, 1, 15);
    auth = launch();
  });
  tearDown(() => directory.delete(recursive: true));

  test('registration and profile identity survive restarts without sharing demo privileges', () async {
    expect(await auth.restore(), isNull);
    await register('  ALEX@example.org ');
    await expectLater(register(), throwsA(AuthFailure.duplicate));
    await expectLater(
      register(demoEmails.first.toUpperCase()),
      throwsA(AuthFailure.duplicate),
    );
    await expectLater(login('wrong'), throwsA(AuthFailure.credentials));
    final grant = await login();
    final account = grant.account;
    expect(account.owner, (name: 'Alex Morgan', role: 'Viewer'));
    expect(account.id, isNot('RS-1042'));
    expect(account.permissions, ['View measurements and history']);
    expect(account.created, now);
    expect(grant.expires, now.add(const Duration(hours: 8)));
    expect((await auth.profiles.read(account.id))!.info.email, email);
    await expectLater(
      auth.checkEmail(demoEmails.last, accountId: account.id),
      throwsA(AuthFailure.duplicate),
    );
    auth = launch();
    expect(await auth.restore(), isNull);
    expect((await login()).account.id, account.id);
    final demo = await auth.signIn(
      demoEmails.first,
      demoPassword,
      remember: false,
    );
    expect(demo.account.owner.role, 'Administrator');
    expect(demo.account.id, 'RS-1042');
  });

  test('weak passwords, bad email and concurrent duplicates are rejected by the repository', () async {
    for (final weak in ['12345678', 'abcdefghi', 'a1']) {
      await expectLater(register(email, weak), throwsA(AuthFailure.password));
    }
    await expectLater(register('x@bad'), throwsA(AuthFailure.email));
    final first = register();
    final second = register();
    await first;
    await expectLater(second, throwsA(AuthFailure.duplicate));
    expect(
      PasswordPolicy.strength(original),
      greaterThan(PasswordPolicy.strength(replacement)),
    );
  });

  test('remembered sessions expire at the boundary, malformed sessions fail closed and sign-out persists', () async {
    await register();
    final grant = await login(original, true);
    auth = launch();
    expect((await auth.restore())!.account.id, grant.account.id);
    now = grant.expires;
    await expectLater(launch().restore(), throwsA(AuthFailure.expired));
    expect(await launch().restore(), isNull);
    auth = launch();
    await login(original, true);
    final store = LocalAuthStore(directory: location);
    final data = (await store.read())!;
    data['session']['id'] = 'missing';
    await store.write(data);
    await expectLater(launch().restore(), throwsA(AuthFailure.invalidSession));
    expect(await launch().restore(), isNull);
    await login(original, true);
    auth = launch();
    await auth.restore();
    auth.available = false;
    await auth.signOut();
    expect(await launch().restore(), isNull);
  });

  test('resends replace links, expiration is enforced on submission, and reset is single use', () async {
    await register();
    await login(original, true);
    final initial = await auth.requestRecovery(email);
    final link = initial.demoLink!;
    await expectLater(
      auth.requestRecovery(email.toUpperCase()),
      throwsA(AuthFailure.cooldown),
    );
    await expectLater(
      auth.validateLink('invalid'),
      throwsA(AuthFailure.invalidLink),
    );
    now = initial.resendAt;
    final second = (await auth.requestRecovery(email)).demoLink!;
    await expectLater(
      auth.validateLink(link),
      throwsA(AuthFailure.invalidLink),
    );
    await auth.validateLink(second);
    now = now.add(const Duration(minutes: 15));
    await expectLater(
      auth.resetPassword(second, replacement),
      throwsA(AuthFailure.expiredLink),
    );
    final third = (await auth.requestRecovery(email)).demoLink!;
    await expectLater(
      auth.resetPassword(third, 'weak'),
      throwsA(AuthFailure.password),
    );
    final reset = auth.resetPassword(third, replacement);
    final replay = auth.resetPassword(third, 'Different123');
    await reset;
    await expectLater(replay, throwsA(AuthFailure.usedLink));
    await expectLater(auth.validateLink(third), throwsA(AuthFailure.usedLink));
    auth = launch();
    expect(await auth.restore(), isNull);
    await expectLater(login(), throwsA(AuthFailure.credentials));
    expect((await login(replacement)).passwordChanged, now);
    await expectLater(
      auth.validateLink(third),
      throwsA(AuthFailure.invalidLink),
    );
  });

  test('unknown addresses get the same simulated lifecycle without creating or changing an account', () async {
    final unknown = await auth.requestRecovery(email);
    final known = await auth.requestRecovery(demoEmails.first);
    expect(unknown.resendAt, known.resendAt);
    await expectLater(
      auth.requestRecovery(email),
      throwsA(AuthFailure.cooldown),
    );
    await auth.validateLink(unknown.demoLink!);
    await register();
    await auth.resetPassword(unknown.demoLink!, replacement);
    await expectLater(
      auth.validateLink(unknown.demoLink!),
      throwsA(AuthFailure.usedLink),
    );
    await expectLater(login(replacement), throwsA(AuthFailure.credentials));
    await login();
  });

  test('password changes require current credentials and invalidate earlier links and remembered sessions', () async {
    await register();
    final link = (await auth.requestRecovery(email)).demoLink!;
    await expectLater(
      auth.changePassword(original, replacement),
      throwsA(AuthFailure.invalidSession),
    );
    await login(original, true);
    await expectLater(
      auth.changePassword('wrong', replacement),
      throwsA(AuthFailure.currentPassword),
    );
    await expectLater(
      auth.changePassword(original, original),
      throwsA(AuthFailure.samePassword),
    );
    await auth.changePassword(original, replacement);
    await expectLater(auth.validateLink(link), throwsA(AuthFailure.usedLink));
    auth = launch();
    expect(await auth.restore(), isNull);
    await expectLater(login(), throwsA(AuthFailure.credentials));
    await login(replacement);
  });

  test(
    'only salts and verifiers persist, with independent salts per account',
    () async {
      await register();
      await register('second@example.org');
      final link = (await auth.requestRecovery(email)).demoLink!;
      await login(original, true);
      final data = (await LocalAuthStore(directory: location).read())!;
      final entries = (data['accounts'] as Map).values;
      expect(entries.map((e) => e['hash']).toSet(), hasLength(2));
      expect(entries.map((e) => e['salt']).toSet(), hasLength(2));
      expect(jsonEncode(data), isNot(contains(email)));
      for (final file in directory.listSync().whereType<File>()) {
        final text = await file.readAsString();
        for (final secret in [original, link, demoPassword]) {
          expect(text, isNot(contains(secret)));
        }
      }
    },
  );

  test('the original alias migrates to Alex and each account keeps its own display name', () async {
    final store = LocalPreferences(directory: location);
    await store.write({'version': 1, 'name': 'Original', 'theme': 'dark'});
    final settings = await SettingsController.restore(store);
    settings.selectAccount('new');
    expect(settings.value.get(Pref.name), isEmpty);
    settings.set(Pref.name, 'Ada');
    settings.selectAccount('RS-1042');
    expect(settings.value.get(Pref.name), 'Original');
    await settings.saved;
    final restored = await SettingsController.restore(store);
    restored.selectAccount('new');
    expect(restored.value.get(Pref.name), 'Ada');
    restored.reset(SettingsGroup.account);
    await restored.saved;
    restored.selectAccount('RS-1042');
    expect(restored.value.get(Pref.name), 'Original');
    expect(restored.value.get(Pref.theme), 'dark');
    expect((await store.read())!.keys, isNot(contains('name')));
    settings.dispose();
    restored.dispose();
  });

  test('unavailability blocks access and recovery until retry', () async {
    auth.available = false;
    await expectLater(register(), throwsA(AuthFailure.unavailable));
    await expectLater(login(), throwsA(AuthFailure.unavailable));
    await expectLater(
      auth.requestRecovery(email),
      throwsA(AuthFailure.unavailable),
    );
    auth.available = true;
    await register();
    await login();
  });
}
