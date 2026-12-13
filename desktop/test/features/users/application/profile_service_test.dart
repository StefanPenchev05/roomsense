import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/users/application/profile_service.dart';
import 'package:roomsense/features/users/application/user_session.dart';
import 'package:roomsense/features/users/domain/account.dart';
import 'package:roomsense/features/users/infrastructure/local_profile_store.dart';
import 'package:roomsense/features/users/infrastructure/profile_photo.dart';
import 'package:roomsense/features/users/infrastructure/simulated_account_source.dart';
import 'package:roomsense/features/users/infrastructure/simulated_session_repository.dart';

void main() {
  late Directory folder;
  final instant = DateTime.utc(2026, 8, 24, 12);
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('profile-test-');
    addTearDown(() => folder.delete(recursive: true));
  });
  ProfileService start({bool viewer = false}) => ProfileService(
    UserSession(
      viewer
          ? const SimulatedSessionRepository(
              profile: (name: 'Sam Lee', role: 'Viewer'),
            )
          : const SimulatedSessionRepository(),
    ),
    const SimulatedAccountSource(),
    LocalProfileStore(directory: () async => folder),
    clock: () => instant,
  );

  PersonalInfo details({String email = 'ada@example.org', Uint8List? photo}) =>
      (
        first: 'Ada',
        last: 'Müller',
        username: 'ada_1',
        email: email,
        bio: 'Lab manager',
        photo: photo,
      );

  test(
    'a fresh session restores personal details, picture and simulated activity',
    () async {
      final service = start();
      final initial = await service.open();
      final picture = await File('assets/images/mark.png').readAsBytes();
      var data = await service.change(
        initial.account,
        initial.data,
        ProfileEvent.updated,
        info: details(photo: picture),
      );
      data = await service.change(initial.account, data, ProfileEvent.password);
      await service.change(initial.account, data, ProfileEvent.enabled);
      final restored = await start().open();
      expect(restored.recovered, isFalse);
      expect(restored.account.id, initial.account.id);
      expect(restored.data.info.fullName, 'Ada Müller');
      expect(restored.data.info.photo, picture);
      expect(restored.data.info.email, 'ada@example.org');
      expect(restored.data.info.username, 'ada_1');
      expect(restored.data.info.bio, 'Lab manager');
      expect(restored.data.latest(ProfileEvent.password), instant);
      expect(restored.data.twoFactor, isTrue);
      expect(restored.data.activity.first.event, ProfileEvent.login);
      expect(restored.data.latest(ProfileEvent.updated), instant);
      await service.change(
        restored.account,
        restored.data,
        ProfileEvent.updated,
        info: details(),
      );
      expect((await start().open()).data.info.photo, isNull);
    },
  );

  test('local edits cannot change assigned permissions or leak into another account', () async {
    final viewer = start(viewer: true);
    final result = await viewer.open();
    await viewer.change(
      result.account,
      result.data,
      ProfileEvent.updated,
      info: details(),
    );
    final file = folder.listSync().single as File;
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(
      json.keys,
      isNot(contains(anyOf('role', 'permissions', 'password', 'token'))),
    );
    json['role'] = 'Administrator';
    json['permissions'] = ['Manage workspace access'];
    await file.writeAsString(jsonEncode(json));
    final restored = await start(viewer: true).open();
    expect(restored.account.owner.role, 'Viewer');
    expect(restored.account.permissions, ['View measurements and history']);
    final separate = await start().open();
    expect(separate.account.id, isNot(restored.account.id));
    expect(separate.data.info.fullName, 'Alex Morgan');
  });

  test('invalid details never replace the saved profile and malformed data recovers', () async {
    final service = start();
    final result = await service.open();
    final data = await service.change(
      result.account,
      result.data,
      ProfileEvent.updated,
      info: details(),
    );
    for (final email in [
      'example',
      'ada.@example.org',
      'ada@example..org',
      'ada@-example.com',
    ]) {
      await expectLater(
        service.change(
          result.account,
          data,
          ProfileEvent.updated,
          info: details(email: email),
        ),
        throwsArgumentError,
      );
    }
    expect((await start().open()).data.info, details());
    final file = folder.listSync().single as File;
    await file.writeAsString('{broken');
    final recovered = await start().open();
    expect(recovered.recovered, isTrue);
    expect(recovered.data.info.fullName, 'Alex Morgan');
    expect(await file.readAsString(), '{broken');
  });

  test('bounded history retains security status in insertion order at identical timestamps', () async {
    var data = (await start().open()).data;
    data = data.record(ProfileEvent.enabled, instant);
    for (var i = 0; i < 80; i++) {
      data = data.record(ProfileEvent.updated, instant);
    }
    expect(data.activity.length, lessThanOrEqualTo(33));
    expect(data.twoFactor, isTrue);
    expect(data.latest(ProfileEvent.password), isNotNull);
    expect(data.latest(ProfileEvent.login), instant);
    expect(data.record(ProfileEvent.disabled, instant).twoFactor, isFalse);
  });

  testWidgets(
    'photo import rejects invalid files and reduces large pictures to a local PNG',
    (tester) async {
      await tester.runAsync(() async {
        await expectLater(
          normalizeProfilePhoto(Uint8List(20)),
          throwsFormatException,
        );
        await expectLater(
          normalizeProfilePhoto(Uint8List(8 * 1024 * 1024 + 1)),
          throwsFormatException,
        );
        final source = await File('assets/images/study.png').readAsBytes();
        final png = await normalizeProfilePhoto(source);
        final header = ByteData.sublistView(png);
        expect(header.getUint32(0), 0x89504e47);
        expect(header.getUint32(16), 512);
        expect(header.getUint32(20), 512);
      });
    },
  );
}
