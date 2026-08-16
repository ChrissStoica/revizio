/// Pure selection / idempotency helpers for due-date notifications (M3).
///
/// Thresholds (mutually exclusive per evaluation):
/// - [NotificationKind.expired]: daysRemaining < 0
/// - [NotificationKind.urgent]: 0 <= daysRemaining <= urgentDays
/// - [NotificationKind.approaching]: urgentDays < daysRemaining <= leadDays
library;

enum NotificationKind {
  approaching,
  urgent,
  expired;

  String get dbValue => name;

  static NotificationKind? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in NotificationKind.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

enum NotificationChannel {
  email,
  inApp;

  String get dbValue {
    switch (this) {
      case NotificationChannel.email:
        return 'email';
      case NotificationChannel.inApp:
        return 'in_app';
    }
  }

  static NotificationChannel? tryParse(String? raw) {
    switch (raw) {
      case 'email':
        return NotificationChannel.email;
      case 'in_app':
        return NotificationChannel.inApp;
      default:
        return null;
    }
  }
}

/// Preference flags that gate which kinds/channels are emitted.
class NotificationPreferenceFlags {
  const NotificationPreferenceFlags({
    this.emailEnabled = false,
    this.inAppEnabled = true,
    this.notifyApproaching = true,
    this.notifyUrgent = true,
    this.notifyExpired = true,
    this.urgentDays = 7,
    this.leadDaysOverride,
  });

  final bool emailEnabled;
  final bool inAppEnabled;
  final bool notifyApproaching;
  final bool notifyUrgent;
  final bool notifyExpired;
  final int urgentDays;

  /// When null, use the tracked service's [notificationDays].
  final int? leadDaysOverride;
}

class OpenInspectionCandidate {
  const OpenInspectionCandidate({
    required this.inspectionId,
    required this.trackedServiceId,
    required this.companyId,
    required this.dueDate,
    required this.notificationDays,
    required this.active,
    required this.openStatus,
  });

  final String inspectionId;
  final String trackedServiceId;
  final String companyId;
  final DateTime dueDate;
  final int notificationDays;
  final bool active;

  /// True when operational status is open (not completed/cancelled).
  final bool openStatus;
}

class NotificationCandidate {
  const NotificationCandidate({
    required this.inspectionId,
    required this.trackedServiceId,
    required this.companyId,
    required this.kind,
    required this.channel,
    required this.daysRemaining,
    required this.leadDays,
    required this.idempotencyKey,
  });

  final String inspectionId;
  final String trackedServiceId;
  final String companyId;
  final NotificationKind kind;
  final NotificationChannel channel;
  final int daysRemaining;
  final int leadDays;
  final String idempotencyKey;
}

/// Calendar-day difference: dueDate − asOf (date-only).
int daysRemainingUntilDue(DateTime dueDate, {required DateTime asOf}) {
  final startOfAsOf = DateTime(asOf.year, asOf.month, asOf.day);
  final startOfDue = DateTime(dueDate.year, dueDate.month, dueDate.day);
  return startOfDue.difference(startOfAsOf).inDays;
}

String notificationIdempotencyKey({
  required String inspectionId,
  required NotificationKind kind,
  required NotificationChannel channel,
}) {
  return '$inspectionId:${kind.dbValue}:${channel.dbValue}';
}

/// Resolves at most one kind for the given remaining days, or null if outside
/// all thresholds.
NotificationKind? resolveNotificationKind({
  required int daysRemaining,
  required int leadDays,
  int urgentDays = 7,
}) {
  final lead = leadDays < 0 ? 0 : leadDays;
  final urgent = urgentDays < 0 ? 0 : urgentDays;

  if (daysRemaining < 0) {
    return NotificationKind.expired;
  }
  if (daysRemaining <= urgent) {
    return NotificationKind.urgent;
  }
  if (daysRemaining <= lead) {
    return NotificationKind.approaching;
  }
  return null;
}

bool _kindAllowed(NotificationKind kind, NotificationPreferenceFlags prefs) {
  switch (kind) {
    case NotificationKind.approaching:
      return prefs.notifyApproaching;
    case NotificationKind.urgent:
      return prefs.notifyUrgent;
    case NotificationKind.expired:
      return prefs.notifyExpired;
  }
}

/// Builds outbox candidates for one open inspection under [prefs].
List<NotificationCandidate> candidatesForInspection({
  required OpenInspectionCandidate inspection,
  required NotificationPreferenceFlags prefs,
  required DateTime asOf,
}) {
  if (!inspection.active || !inspection.openStatus) {
    return const [];
  }

  final leadDays = prefs.leadDaysOverride ?? inspection.notificationDays;
  final days = daysRemainingUntilDue(inspection.dueDate, asOf: asOf);
  final kind = resolveNotificationKind(
    daysRemaining: days,
    leadDays: leadDays,
    urgentDays: prefs.urgentDays,
  );
  if (kind == null || !_kindAllowed(kind, prefs)) {
    return const [];
  }

  final channels = <NotificationChannel>[
    if (prefs.inAppEnabled) NotificationChannel.inApp,
    if (prefs.emailEnabled) NotificationChannel.email,
  ];

  return [
    for (final channel in channels)
      NotificationCandidate(
        inspectionId: inspection.inspectionId,
        trackedServiceId: inspection.trackedServiceId,
        companyId: inspection.companyId,
        kind: kind,
        channel: channel,
        daysRemaining: days,
        leadDays: leadDays,
        idempotencyKey: notificationIdempotencyKey(
          inspectionId: inspection.inspectionId,
          kind: kind,
          channel: channel,
        ),
      ),
  ];
}

/// Deduplicate by idempotency key (first wins). Safe for merge of batches.
List<NotificationCandidate> dedupeByIdempotencyKey(
  Iterable<NotificationCandidate> input,
) {
  final seen = <String>{};
  final out = <NotificationCandidate>[];
  for (final item in input) {
    if (seen.add(item.idempotencyKey)) {
      out.add(item);
    }
  }
  return out;
}

/// Simulate outbox insert with unique idempotency keys: retries / re-runs
/// that see an existing successful key do not create another row.
class IdempotentOutboxSimulator {
  final Map<String, String> _statusByKey = {};

  /// Returns true if a new pending row was created.
  bool enqueue(NotificationCandidate candidate, {required String status}) {
    final existing = _statusByKey[candidate.idempotencyKey];
    if (existing != null) {
      // Already enqueued (pending/sent/failed). Do not insert again.
      return false;
    }
    _statusByKey[candidate.idempotencyKey] = status;
    return true;
  }

  /// Failed → pending retry keeps the same key (no duplicate).
  bool markFailedForRetry(String idempotencyKey) {
    final existing = _statusByKey[idempotencyKey];
    if (existing == null) return false;
    if (existing == 'sent') return false;
    _statusByKey[idempotencyKey] = 'pending';
    return true;
  }

  bool markSent(String idempotencyKey) {
    if (!_statusByKey.containsKey(idempotencyKey)) return false;
    _statusByKey[idempotencyKey] = 'sent';
    return true;
  }

  String? statusOf(String key) => _statusByKey[key];

  int get size => _statusByKey.length;
}
