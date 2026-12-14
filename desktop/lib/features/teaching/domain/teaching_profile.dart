import 'priorities.dart';

enum Flexibility {
  close('Stay close to my targets'),
  balanced('Allow small differences'),
  flexible('Flexible');

  const Flexibility(this.label);
  final String label;
}

enum Facility {
  projector('Projector'),
  board('Whiteboard'),
  computers('Computers'),
  power('Power outlets'),
  video('Video conferencing'),
  tables('Movable tables');

  const Facility(this.label);
  final String label;
}

enum Accessibility {
  stepFree('Step-free access'),
  desks('Accessible desks'),
  hearing('Hearing loop');

  const Accessibility(this.label);
  final String label;
}

/// Input bounds are for a personal planning form. They are never used as
/// global sensor thresholds, alert limits or mandatory safety rules.
enum Target {
  cool('Minimum temperature', 5, 40),
  warm('Maximum temperature', 5, 40),
  dry('Minimum humidity', 0, 100),
  humid('Maximum humidity', 0, 100),
  carbon('Maximum CO₂', 300, 10000),
  sound('Maximum noise', 0, 140),
  students('Students', 1, 10000),
  capacity('Minimum seats', 1, 10000),
  duration('Duration in minutes', 1, 1440);

  const Target(this.label, this.min, this.max);
  final String label;
  final int min, max;
  bool get temperature => this == cool || this == warm;
  bool get whole => index >= students.index;
  bool accepts(num v) =>
      v.isFinite && v >= min && v <= max && (!whole || v is int);
}

class TeachingProfile {
  TeachingProfile({
    required this.id,
    required this.name,
    this.description = '',
    Map<Target, num> targets = defaults,
    this.flexibility = Flexibility.balanced,
    this.locations = '',
    Set<Facility> requiredFacilities = const {},
    Set<Facility> preferredFacilities = const {},
    Set<Accessibility> accessibility = const {},
    this.startsAt,
    this.setupMinutes = 0,
    this.requireAvailability = true,
    Priorities? priorities,
  }) : priorities = priorities ?? Priorities(),
       targets = Map.unmodifiable(targets),
       requiredFacilities = Set.unmodifiable(requiredFacilities),
       preferredFacilities = Set.unmodifiable(preferredFacilities),
       accessibility = Set.unmodifiable(accessibility);

  static const defaults = {
    Target.cool: 20,
    Target.warm: 23,
    Target.dry: 40,
    Target.humid: 60,
    Target.carbon: 900,
    Target.sound: 45,
    Target.students: 20,
    Target.capacity: 20,
    Target.duration: 60,
  };
  final int id;
  final String name, description, locations;
  final Map<Target, num> targets;
  final Flexibility flexibility;
  final Set<Facility> requiredFacilities, preferredFacilities;
  final Set<Accessibility> accessibility;
  final DateTime? startsAt;
  final int setupMinutes;
  final bool requireAvailability;
  final Priorities priorities;

  DateTime? get availableFrom =>
      startsAt?.subtract(Duration(minutes: setupMinutes));
  DateTime? get endsAt =>
      startsAt?.add(Duration(minutes: targets[Target.duration]! as int));

  static String? nameError(String name) =>
      name.trim().isEmpty ||
          name.trim() != name ||
          name.length > 60 ||
          RegExp(r'[\x00-\x1f]').hasMatch(name)
      ? 'Enter a profile name of up to 60 characters.'
      : null;

  static Map<Target, String> conflicts(Map<Target, num> targets) {
    final errors = <Target, String>{};
    void check(
      Target low,
      Target high,
      String error, {
      bool allowEqual = false,
    }) {
      final a = targets[low], b = targets[high];
      if (a != null && b != null && (a > b || !allowEqual && a == b)) {
        errors[high] = error;
      }
    }

    check(Target.cool, Target.warm, 'Choose a higher maximum.');
    check(Target.dry, Target.humid, 'Choose a higher maximum.');
    check(
      Target.students,
      Target.capacity,
      'Allow at least one seat per student.',
      allowEqual: true,
    );
    return errors;
  }

  bool get valid =>
      id > 0 &&
      nameError(name) == null &&
      description.length <= 240 &&
      locations.length <= 200 &&
      Target.values.every(
        (t) => targets[t] != null && t.accepts(targets[t]!),
      ) &&
      conflicts(targets).isEmpty &&
      requiredFacilities.intersection(preferredFacilities).isEmpty &&
      const {0, 15, 30}.contains(setupMinutes) &&
      (startsAt == null
          ? setupMinutes == 0
          : startsAt!.isUtc &&
                startsAt!.year >= 2000 &&
                startsAt!.year < 10000);
}

/// Active and default are independent. If the active profile is removed,
/// its default takes over. The empty collection has no selections.
class TeachingBook {
  TeachingBook(
    this.owner, {
    List<TeachingProfile> profiles = const [],
    this.activeId,
    this.defaultId,
    this.nextId = 1,
  }) : profiles = List.unmodifiable(profiles);

  final String owner;
  final List<TeachingProfile> profiles;
  final int? activeId, defaultId;
  final int nextId;
  TeachingProfile? get active =>
      profiles.where((p) => p.id == activeId).firstOrNull;
  TeachingProfile? get preferred =>
      profiles.where((p) => p.id == defaultId).firstOrNull;
  bool duplicateName(String name, int id) => profiles.any(
    (p) => p.id != id && p.name.toLowerCase() == name.toLowerCase(),
  );

  bool get valid =>
      nextId > 0 &&
      (profiles.isEmpty
          ? activeId == null && defaultId == null
          : active != null && preferred != null) &&
      profiles.every((p) => p.id < nextId && p.valid) &&
      profiles.map((p) => p.id).toSet().length == profiles.length &&
      profiles.map((p) => p.name.toLowerCase()).toSet().length ==
          profiles.length;

  TeachingBook put(TeachingProfile profile) {
    final adding = profile.id == nextId;
    if (!adding && !profiles.any((p) => p.id == profile.id)) {
      throw const FormatException();
    }
    return TeachingBook(
      owner,
      profiles: [
        for (final p in profiles) p.id == profile.id ? profile : p,
        if (adding) profile,
      ],
      activeId: profile.id,
      defaultId: defaultId ?? profile.id,
      nextId: adding ? nextId + 1 : nextId,
    );
  }

  TeachingBook select(int id, {bool makeDefault = false}) => TeachingBook(
    owner,
    profiles: profiles,
    activeId: id,
    defaultId: makeDefault ? id : defaultId,
    nextId: nextId,
  );

  TeachingBook removeActive() {
    final rest = profiles.where((p) => p.id != activeId).toList();
    final fallback = activeId == defaultId ? rest.firstOrNull?.id : defaultId;
    return TeachingBook(
      owner,
      profiles: rest,
      activeId: fallback,
      defaultId: fallback,
      nextId: nextId,
    );
  }
}

abstract interface class TeachingStore {
  Future<TeachingBook?> read(String account);
  Future<void> write(TeachingBook data, {required void Function() checkAccess});
}
