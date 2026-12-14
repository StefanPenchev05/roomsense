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

/// Simulated teaching inventory attached to the directory's stable room ID.
/// Missing provider data is different from a known empty equipment list.
enum Schedule { open, middayClosure, closed, unknown }

class Classroom {
  const Classroom({
    this.seats,
    this.facilities,
    this.access,
    this.schedule = Schedule.unknown,
  });
  final int? seats;
  final Set<Facility>? facilities;
  final Set<Accessibility>? access;
  final Schedule schedule;

  /// UTC half-open intervals. Include setup, even across a day boundary.
  bool? available(DateTime from, DateTime until) {
    switch (schedule) {
      case Schedule.unknown:
        return null;
      case Schedule.closed:
        return false;
      case Schedule.open:
        return true;
      case Schedule.middayClosure:
        final start = from.toUtc();
        var noon = DateTime.utc(start.year, start.month, start.day, 12);
        while (noon.isBefore(until)) {
          if (start.isBefore(noon.add(const Duration(hours: 2)))) return false;
          noon = noon.add(const Duration(days: 1));
        }
        return true;
    }
  }
}
