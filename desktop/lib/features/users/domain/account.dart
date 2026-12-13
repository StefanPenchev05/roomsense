import 'dart:typed_data';

import 'user_profile.dart';

/// Assigned account information comes from the session, never the editable file.
class Account {
  const Account({
    required this.id,
    required this.owner,
    required this.workspace,
    required this.created,
    required this.active,
    required this.permissions,
  });
  final String id;
  final UserProfile owner;
  final String workspace;
  final DateTime created;
  final bool active;
  final List<String> permissions;
}

typedef PersonalInfo = ({
  String first,
  String last,
  String username,
  String email,
  String bio,
  Uint8List? photo,
});

enum ProfileField { first, last, username, email, bio }

bool validEmail(String email) =>
    email.length <= 254 &&
    !email.contains('..') &&
    !email.contains('.@') &&
    RegExp(
      r'^[^\s@.<>][^\s@<>]{0,63}@'
      r'(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,63}$',
    ).hasMatch(email);

Map<ProfileField, String> identityErrors(
  String first,
  String last,
  String email,
) {
  bool badName(String name) =>
      name.trim().isEmpty ||
      name.trim() != name ||
      name.length > 48 ||
      !RegExp(r'\p{L}', unicode: true).hasMatch(name) ||
      RegExp(r'[\x00-\x1f]').hasMatch(name);
  return {
    if (badName(first))
      ProfileField.first: 'Enter a first name of up to 48 characters.',
    if (badName(last))
      ProfileField.last: 'Enter a last name of up to 48 characters.',
    if (!validEmail(email)) ProfileField.email: 'Enter a valid email address.',
  };
}

extension PersonalInfoRules on PersonalInfo {
  String get fullName => '$first $last'.trim();

  Map<ProfileField, String> get errors {
    final errors = identityErrors(first, last, email);
    if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{2,31}$').hasMatch(username)) {
      errors[ProfileField.username] = 'Use 3–32 letters, numbers, dots, underscores or hyphens. Start with a letter or number.';
    }
    if (bio.length > 280) {
      errors[ProfileField.bio] = 'Use up to 280 characters.';
    }
    return errors;
  }
}

enum ProfileEvent {
  login('Signed in'),
  logout('Signed out'),
  updated('Profile updated'),
  password('Password changed'),
  enabled('Two-factor authentication enabled'),
  disabled('Two-factor authentication disabled');

  const ProfileEvent(this.label);
  final String label;
}

typedef Activity = ({ProfileEvent event, DateTime at});

/// Editable information and simulated event history. No authentication material.
class ProfileRecord {
  const ProfileRecord(this.info, this.activity);
  final PersonalInfo info;
  final List<Activity> activity;

  DateTime? latest(ProfileEvent type) =>
      activity.where((a) => a.event == type).firstOrNull?.at;
  bool get twoFactor =>
      activity
          .where(
            (a) =>
                a.event == ProfileEvent.enabled ||
                a.event == ProfileEvent.disabled,
          )
          .firstOrNull
          ?.event ==
      ProfileEvent.enabled;

  ProfileRecord record(
    ProfileEvent event,
    DateTime at, {
    PersonalInfo? changes,
  }) {
    final entries = [(event: event, at: at.toUtc()), ...activity];
    // Retain the latest security state even after it leaves the recent timeline.
    final keep = {
      entries.indexWhere(
        (a) =>
            a.event == ProfileEvent.enabled || a.event == ProfileEvent.disabled,
      ),
      entries.indexWhere((a) => a.event == ProfileEvent.password),
      entries.indexWhere((a) => a.event == ProfileEvent.login),
    };
    return ProfileRecord(
      changes ?? info,
      List.unmodifiable([
        for (final (index, item) in entries.indexed)
          if (index < 30 || keep.contains(index)) item,
      ]),
    );
  }
}

abstract interface class ProfileStore {
  Future<ProfileRecord?> read(String accountId);
  Future<void> write(String accountId, ProfileRecord profile);
}
