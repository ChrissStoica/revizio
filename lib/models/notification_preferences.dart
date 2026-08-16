import '../core/notifications/notification_selection.dart';
import 'json_readers.dart';

class NotificationPreferences {
  const NotificationPreferences({
    required this.id,
    required this.companyId,
    this.userId,
    this.emailEnabled = false,
    this.inAppEnabled = true,
    this.notifyApproaching = true,
    this.notifyUrgent = true,
    this.notifyExpired = true,
    this.urgentDays = 7,
    this.leadDaysOverride,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String? userId;
  final bool emailEnabled;
  final bool inAppEnabled;
  final bool notifyApproaching;
  final bool notifyUrgent;
  final bool notifyExpired;
  final int urgentDays;
  final int? leadDaysOverride;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  NotificationPreferenceFlags get flags => NotificationPreferenceFlags(
        emailEnabled: emailEnabled,
        inAppEnabled: inAppEnabled,
        notifyApproaching: notifyApproaching,
        notifyUrgent: notifyUrgent,
        notifyExpired: notifyExpired,
        urgentDays: urgentDays,
        leadDaysOverride: leadDaysOverride,
      );

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      userId: readString(json, const ['userId', 'user_id']),
      emailEnabled:
          readBool(json, const ['emailEnabled', 'email_enabled']) ?? false,
      inAppEnabled:
          readBool(json, const ['inAppEnabled', 'in_app_enabled']) ?? true,
      notifyApproaching: readBool(
            json,
            const ['notifyApproaching', 'notify_approaching'],
          ) ??
          true,
      notifyUrgent:
          readBool(json, const ['notifyUrgent', 'notify_urgent']) ?? true,
      notifyExpired:
          readBool(json, const ['notifyExpired', 'notify_expired']) ?? true,
      urgentDays: readInt(json, const ['urgentDays', 'urgent_days']) ?? 7,
      leadDaysOverride:
          readInt(json, const ['leadDaysOverride', 'lead_days_override']),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseUpdateJson() {
    return {
      'email_enabled': emailEnabled,
      'in_app_enabled': inAppEnabled,
      'notify_approaching': notifyApproaching,
      'notify_urgent': notifyUrgent,
      'notify_expired': notifyExpired,
      'urgent_days': urgentDays,
      'lead_days_override': leadDaysOverride,
    };
  }

  NotificationPreferences copyWith({
    bool? emailEnabled,
    bool? inAppEnabled,
    bool? notifyApproaching,
    bool? notifyUrgent,
    bool? notifyExpired,
    int? urgentDays,
    int? leadDaysOverride,
    bool clearLeadDaysOverride = false,
  }) {
    return NotificationPreferences(
      id: id,
      companyId: companyId,
      userId: userId,
      emailEnabled: emailEnabled ?? this.emailEnabled,
      inAppEnabled: inAppEnabled ?? this.inAppEnabled,
      notifyApproaching: notifyApproaching ?? this.notifyApproaching,
      notifyUrgent: notifyUrgent ?? this.notifyUrgent,
      notifyExpired: notifyExpired ?? this.notifyExpired,
      urgentDays: urgentDays ?? this.urgentDays,
      leadDaysOverride: clearLeadDaysOverride
          ? null
          : (leadDaysOverride ?? this.leadDaysOverride),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
