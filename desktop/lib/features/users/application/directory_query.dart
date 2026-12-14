import '../domain/access.dart';
import '../domain/account.dart';

enum UserOrder {
  newest('Newest first'),
  name('Name A–Z'),
  login('Last login'),
  oldest('Oldest first');

  const UserOrder(this.label);
  final String label;
}

List<Member> selectMembers(
  DirectoryReport data, {
  String query = '',
  AppRole? role,
  bool? active,
  UserOrder order = UserOrder.newest,
}) {
  final text = query.trim().toLowerCase();
  final result = data.members.values
      .where(
        (m) =>
            (active == null || m.active == active) &&
            (role == null || role == m.role) &&
            [
              m.info.fullName,
              m.info.username,
              m.info.email,
              m.id,
            ].join(' ').toLowerCase().contains(text),
      )
      .toList();
  result.sort((a, b) {
    final primary = switch (order) {
      UserOrder.newest => b.account.created.compareTo(a.account.created),
      UserOrder.oldest => a.account.created.compareTo(b.account.created),
      UserOrder.login => (b.lastLogin?.microsecondsSinceEpoch ?? 0).compareTo(
        a.lastLogin?.microsecondsSinceEpoch ?? 0,
      ),
      UserOrder.name => 0,
    };
    return primary != 0
        ? primary
        : a.info.fullName.toLowerCase().compareTo(
            b.info.fullName.toLowerCase(),
          );
  });
  return result;
}

List<AccessEvent> selectActivity(
  DirectoryReport data, {
  String query = '',
  AuditAction? action,
  bool newest = true,
  required String Function(String) tr,
}) {
  final text = query.trim().toLowerCase();
  String who(String? id) =>
      id == null ? '' : '$id ${data.members[id]?.info.fullName}';
  final matches = data.events
      .where(
        (e) =>
            (action == null || e.action == action) &&
            [
              tr(e.action.label),
              who(e.actor),
              who(e.target),
              if (e.sessionNumber != null) '#${e.sessionNumber}',
              if (e.role != null) tr(e.role!.label),
              for (final p in e.permissions) tr(p.label),
            ].join(' ').toLowerCase().contains(text),
      )
      .toList();
  return newest ? matches : matches.reversed.toList();
}
