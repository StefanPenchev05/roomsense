import 'package:roomsense/features/settings/application/notification_policy.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/alerts.dart';
import 'detection.dart';

/// Session-independent records, account-specific delivery and acknowledgements.
/// Only completed acquisitions advance the state machine.
class AlertEngine {
  AlertEngine(this.book);
  final AlertBook book;
  final _pending = <String, DateTime>{};

  void observe(
    Snapshot? snapshot,
    DateTime now, {
    required String user,
    ({String id, String name})? simulatedOwner,
    required Preferences preferences,
    bool failed = false,
    bool slow = false,
    bool reset = false,
    bool rulesChanged = false,
  }) {
    final stale =
        snapshot != null &&
        snapshot.timestamps.isNotEmpty &&
        now.difference(snapshot.syncedAt) >= staleAfter;
    final available = !failed && snapshot != null && snapshot.online && !stale;
    final findings = <Finding>[
      if (failed || snapshot == null)
        Finding(AlertType.sync, now)
      else ...[
        for (final fault in snapshot.issues)
          Finding(AlertType.forFault(fault), now),
        if (snapshot.online && stale) Finding(AlertType.sync, now),
        if (available) ...[
          if (slow && !snapshot.faults.contains(SystemFault.latency))
            Finding(AlertType.degraded, now),
          ...detect(snapshot, now),
        ],
      ],
    ];
    final previous = {
      for (final record in book.records) record.origin.key: record,
    };
    if (!book.imported &&
        available &&
        snapshot.timestamps.isNotEmpty &&
        snapshot.inventory.isNotEmpty) {
      final past = priorViolations(snapshot).toList()
        ..sort((a, b) => a.end.compareTo(b.end));
      for (final run in past) {
        final f = run.finding;
        final rule = book.ruleFor(f);
        if (!rule.enabled ||
            rule.severity.index > f.severity.index ||
            run.end.difference(f.since).inSeconds < rule.delay) {
          continue;
        }
        final record =
            AlertRecord(
                book.records.length + 1,
                f,
                run.last,
                occurrence: (previous[f.key]?.occurrence ?? 0) + 1,
              )
              ..latest = run.latest
              ..changes.addAll(run.changes)
              ..observations = run.count
              ..resolved = run.end
              ..reason = ResolutionReason.recovered;
        previous[f.key] = record;
        book.records.add(record);
      }
      book.imported = true;
    }
    void notify(AlertRecord record, NoticeEvent event) {
      final f = record.origin;
      final level = event == NoticeEvent.recovered
          ? Severity.info
          : record.severity;
      final kind = switch (f.type.category) {
        AlertCategory.environment =>
          event == NoticeEvent.recovered
              ? Notice.conditions
              : Notice.thresholds,
        AlertCategory.device => Notice.devices,
        AlertCategory.infrastructure =>
          f.type == AlertType.server || f.type == AlertType.backend
              ? Notice.server
              : Notice.health,
      };
      if (book.notices.any(
        (n) => n.user == user && n.recordId == record.id && n.event == event,
      )) {
        return;
      }
      final delivery = notificationDelivery(preferences, kind, level.index);
      final blocked = delivery.index < Delivery.inApp.index;
      // Keep a delivery receipt even when muted or dismissed. Enabling
      // notifications later must not replay old events.
      book.notices.add(
        AlertNotice(
          user,
          now,
          level,
          event,
          delivery.name,
          recordId: record.id,
          removed: blocked,
        ),
      );
    }

    final seen = <String>{};
    final excluded = <String>{};
    final unavailableDevices = <String>{};
    final unavailableSensors = <String>{};
    for (final f in findings) {
      if (f.type.category == AlertCategory.device) {
        if (f.metric == null) {
          unavailableDevices.add(f.deviceId!);
        } else {
          unavailableSensors.add('${f.deviceId}/${f.sensor}/${f.metric}');
        }
      }
      final rule = book.ruleFor(f);
      if (!rule.enabled ||
          (f.type == AlertType.threshold &&
              f.severity.index < rule.severity.index)) {
        excluded.add(f.key);
        continue;
      }
      if (!seen.add(f.key)) continue;
      final level = f.type == AlertType.threshold ? f.severity : rule.severity;
      final old = previous[f.key];
      if (old != null && old.active) {
        old.resolvingSince = null;
        if (!now.isBefore(old.last)) {
          final escalated = level.index > old.severity.index;
          if (level != old.severity) {
            old.changes.add((time: now, severity: level));
          }
          if (now.isAfter(old.last) && !rulesChanged) old.observations++;
          old.latest = f.at(old.origin.since, level);
          old.last = now;
          if (escalated &&
              book.notices.any(
                (n) =>
                    n.user == user &&
                    n.recordId == old.id &&
                    n.event == NoticeEvent.opened,
              )) {
            notify(old, NoticeEvent.escalated);
          }
        }
        continue;
      }
      final start = _pending.putIfAbsent(f.key, () {
        if (old != null ||
            rulesChanged ||
            f.since.isAfter(now) ||
            rule.delay > 0) {
          return now;
        }
        return f.since;
      });
      if (now.difference(start).inSeconds < rule.delay) continue;
      _pending.remove(f.key);
      final record = AlertRecord(
        book.records.length + 1,
        f.at(start, level),
        now,
        created: now,
        occurrence: (old?.occurrence ?? 0) + 1,
      );
      // The simulator supplies one acknowledgement for the initial demo
      // administrator. Subsequent occurrences need a fresh acknowledgement.
      if (old == null &&
          simulatedOwner != null &&
          f.type == AlertType.threshold &&
          f.deviceId != null &&
          snapshot?.acknowledged.contains('${f.deviceId}/${f.metric!.name}') ==
              true) {
        record.acknowledgements[simulatedOwner.id] = (
          name: simulatedOwner.name,
          time: now,
        );
      }
      book.records.add(record);
    }
    _pending.removeWhere((key, _) => !seen.contains(key));
    for (final record in book.active.toList()) {
      final f = record.origin;
      if (seen.contains(f.key)) {
        notify(record, NoticeEvent.opened);
        continue;
      }
      final rule = book.ruleFor(f);
      final infra = f.type.category == AlertCategory.infrastructure;
      final blocked =
          !available ||
          (f.metric != null && unavailableDevices.contains(f.deviceId)) ||
          (f.type == AlertType.threshold &&
              unavailableSensors.contains(
                '${f.deviceId}/${f.sensor}/${f.metric}',
              ));
      final retired =
          !infra &&
          available &&
          !snapshot.rooms.any(
            (r) => r.id == f.roomId && r.devices.any((d) => d.id == f.deviceId),
          ) &&
          !(f.roomId == null &&
              snapshot.unassigned.any((d) => d.id == f.deviceId));
      // An unreachable server cannot demonstrate that its backend recovered.
      final unknown = infra
          ? (f.type == AlertType.backend &&
                    (failed || snapshot?.piOnline != true)) ||
                (f.type == AlertType.server && (failed || snapshot == null)) ||
                (f.type.fault != null &&
                    (failed ||
                        snapshot?.piOnline != true ||
                        snapshot!.faults.contains(SystemFault.tunnel)))
          : blocked;
      if (unknown && !retired && rule.enabled) {
        record.resolvingSince = null;
        continue;
      }
      record.resolvingSince ??= now;
      final changed =
          !rule.enabled || (rulesChanged && excluded.contains(f.key));
      if (!changed &&
          !retired &&
          !reset &&
          now.difference(record.resolvingSince!).inSeconds < rule.recovery) {
        continue;
      }
      record.resolved = now.isBefore(record.last) ? record.last : now;
      record.reason = changed
          ? ResolutionReason.rule
          : retired
          ? ResolutionReason.moved
          : ResolutionReason.recovered;
      if (record.reason == ResolutionReason.recovered) {
        notify(record, NoticeEvent.recovered);
      }
    }
  }
}
