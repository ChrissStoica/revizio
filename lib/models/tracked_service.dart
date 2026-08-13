import 'json_readers.dart';

/// Recurring service followed for a customer (tenant-scoped).
class TrackedService {
  const TrackedService({
    required this.id,
    required this.customerId,
    required this.title,
    required this.location,
    required this.recurrenceMonths,
    this.companyId,
    this.serviceTypeId,
    this.serviceTypeName = '',
    this.notificationDays = 30,
    this.notes = '',
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? companyId;
  final String customerId;
  final String? serviceTypeId;

  /// Display name from join / local category fallback.
  final String serviceTypeName;
  final String title;
  final String location;
  final int recurrenceMonths;
  final int notificationDays;
  final String notes;
  final bool active;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory TrackedService.fromJson(Map<String, dynamic> json) {
    String typeName = readString(json, const ['serviceTypeName', 'category']) ?? '';
    final nestedType = json['service_types'];
    if (typeName.isEmpty && nestedType is Map<String, dynamic>) {
      typeName = readString(nestedType, const ['name']) ?? '';
    }

    return TrackedService(
      id: requireString(json, const ['id']),
      companyId: readString(json, const ['companyId', 'company_id']),
      customerId: requireString(json, const ['customerId', 'customer_id']),
      serviceTypeId: readString(json, const ['serviceTypeId', 'service_type_id']),
      serviceTypeName: typeName,
      title: requireString(json, const ['title']),
      location: readString(json, const ['location']) ?? '',
      recurrenceMonths: readInt(
            json,
            const ['recurrenceMonths', 'recurrence_months'],
          ) ??
          12,
      notificationDays: readInt(
            json,
            const ['notificationDays', 'notification_days'],
          ) ??
          30,
      notes: readString(json, const ['notes']) ?? '',
      active: readBool(json, const ['active']) ?? true,
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'title': title,
      'location': location,
      'recurrenceMonths': recurrenceMonths,
      'notificationDays': notificationDays,
      'notes': notes,
      'active': active,
      if (companyId != null) 'companyId': companyId,
      if (serviceTypeId != null) 'serviceTypeId': serviceTypeId,
      if (serviceTypeName.isNotEmpty) 'serviceTypeName': serviceTypeName,
    };
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      if (companyId != null) 'company_id': companyId,
      'customer_id': customerId,
      if (serviceTypeId != null) 'service_type_id': serviceTypeId,
      'title': title,
      'location': location,
      'recurrence_months': recurrenceMonths,
      'notification_days': notificationDays,
      'notes': notes,
      'active': active,
    };
  }

  TrackedService copyWith({
    String? id,
    String? companyId,
    String? customerId,
    String? serviceTypeId,
    String? serviceTypeName,
    String? title,
    String? location,
    int? recurrenceMonths,
    int? notificationDays,
    String? notes,
    bool? active,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TrackedService(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      customerId: customerId ?? this.customerId,
      serviceTypeId: serviceTypeId ?? this.serviceTypeId,
      serviceTypeName: serviceTypeName ?? this.serviceTypeName,
      title: title ?? this.title,
      location: location ?? this.location,
      recurrenceMonths: recurrenceMonths ?? this.recurrenceMonths,
      notificationDays: notificationDays ?? this.notificationDays,
      notes: notes ?? this.notes,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
