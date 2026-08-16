import '../core/notifications/notification_selection.dart';
import 'json_readers.dart';

enum NotificationOutboxStatus {
  pending,
  processing,
  sent,
  failed,
  skipped;

  String get dbValue => name;

  static NotificationOutboxStatus fromDb(String? raw) {
    for (final value in NotificationOutboxStatus.values) {
      if (value.name == raw) return value;
    }
    return NotificationOutboxStatus.pending;
  }
}

class NotificationOutboxItem {
  const NotificationOutboxItem({
    required this.id,
    required this.companyId,
    required this.serviceInspectionId,
    required this.trackedServiceId,
    required this.channel,
    required this.kind,
    required this.idempotencyKey,
    required this.status,
    this.payload = const {},
    this.scheduledFor,
    this.attempts = 0,
    this.lastError = '',
    this.sentAt,
    this.readAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String serviceInspectionId;
  final String trackedServiceId;
  final NotificationChannel channel;
  final NotificationKind kind;
  final String idempotencyKey;
  final NotificationOutboxStatus status;
  final Map<String, dynamic> payload;
  final DateTime? scheduledFor;
  final int attempts;
  final String lastError;
  final DateTime? sentAt;
  final DateTime? readAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isUnread => channel == NotificationChannel.inApp && readAt == null;

  String get serviceTitle =>
      (payload['service_title'] as String?)?.trim().isNotEmpty == true
          ? payload['service_title'] as String
          : 'Serviciu';

  int? get daysRemaining {
    final value = payload['days_remaining'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  factory NotificationOutboxItem.fromJson(Map<String, dynamic> json) {
    final channel =
        NotificationChannel.tryParse(
          readString(json, const ['channel']),
        ) ??
        NotificationChannel.inApp;
    final kind =
        NotificationKind.tryParse(readString(json, const ['kind'])) ??
        NotificationKind.approaching;

    Map<String, dynamic> payload = {};
    final rawPayload = json['payload'];
    if (rawPayload is Map) {
      payload = Map<String, dynamic>.from(rawPayload);
    }

    return NotificationOutboxItem(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      serviceInspectionId: requireString(
        json,
        const ['serviceInspectionId', 'service_inspection_id'],
      ),
      trackedServiceId: requireString(
        json,
        const ['trackedServiceId', 'tracked_service_id'],
      ),
      channel: channel,
      kind: kind,
      idempotencyKey: requireString(
        json,
        const ['idempotencyKey', 'idempotency_key'],
      ),
      status: NotificationOutboxStatus.fromDb(
        readString(json, const ['status']),
      ),
      payload: payload,
      scheduledFor:
          readDateTime(json, const ['scheduledFor', 'scheduled_for']),
      attempts: readInt(json, const ['attempts']) ?? 0,
      lastError: readString(json, const ['lastError', 'last_error']) ?? '',
      sentAt: readDateTime(json, const ['sentAt', 'sent_at']),
      readAt: readDateTime(json, const ['readAt', 'read_at']),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }
}
