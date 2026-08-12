import 'json_readers.dart';

class ServiceType {
  const ServiceType({
    required this.id,
    required this.companyId,
    required this.name,
    required this.defaultRecurrenceMonths,
    required this.defaultNotificationDays,
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String name;
  final int defaultRecurrenceMonths;
  final int defaultNotificationDays;
  final bool active;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ServiceType.fromJson(Map<String, dynamic> json) {
    return ServiceType(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      name: requireString(json, const ['name']),
      defaultRecurrenceMonths: readInt(
            json,
            const ['defaultRecurrenceMonths', 'default_recurrence_months'],
          ) ??
          12,
      defaultNotificationDays: readInt(
            json,
            const ['defaultNotificationDays', 'default_notification_days'],
          ) ??
          30,
      active: readBool(json, const ['active']) ?? true,
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      'company_id': companyId,
      'name': name,
      'default_recurrence_months': defaultRecurrenceMonths,
      'default_notification_days': defaultNotificationDays,
      'active': active,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'name': name,
      'default_recurrence_months': defaultRecurrenceMonths,
      'default_notification_days': defaultNotificationDays,
      'active': active,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  ServiceType copyWith({
    String? id,
    String? companyId,
    String? name,
    int? defaultRecurrenceMonths,
    int? defaultNotificationDays,
    bool? active,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ServiceType(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      defaultRecurrenceMonths:
          defaultRecurrenceMonths ?? this.defaultRecurrenceMonths,
      defaultNotificationDays:
          defaultNotificationDays ?? this.defaultNotificationDays,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
