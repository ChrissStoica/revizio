import 'json_readers.dart';

/// Operational lifecycle for a revision (Supabase `operational_status`).
abstract final class OperationalStatus {
  static const scheduled = 'scheduled';
  static const inProgress = 'in_progress';
  static const completed = 'completed';
  static const cancelled = 'cancelled';
}

class ServiceRevision {
  const ServiceRevision({
    required this.id,
    required this.customerId,
    required this.title,
    required this.category,
    required this.location,
    required this.lastInspectionDate,
    required this.nextInspectionDate,
    required this.recurrenceMonths,
    this.notes = '',
    this.contacted = false,
    this.companyId,
    this.serviceTypeId,
    this.operationalStatus = OperationalStatus.scheduled,
    this.assignedUserId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;

  /// Owning tenant company (Supabase). Optional for local MVP rows.
  final String? companyId;
  final String customerId;

  /// Supabase `service_type_id`. Optional while local MVP uses [category].
  final String? serviceTypeId;

  final String title;

  /// Local / display category name (MVP). Prefer [serviceTypeId] for cloud.
  final String category;
  final String location;
  final DateTime lastInspectionDate;
  final DateTime nextInspectionDate;
  final int recurrenceMonths;
  final String notes;
  final bool contacted;
  final String operationalStatus;
  final String? assignedUserId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Accepts local camelCase JSON and Supabase snake_case rows.
  ///
  /// Optional nested `service_types.name` (from a join) fills [category].
  factory ServiceRevision.fromJson(Map<String, dynamic> json) {
    String category = readString(json, const ['category']) ?? '';
    final nestedType = json['service_types'];
    if (category.isEmpty && nestedType is Map<String, dynamic>) {
      category = readString(nestedType, const ['name']) ?? '';
    }

    return ServiceRevision(
      id: requireString(json, const ['id']),
      companyId: readString(json, const ['companyId', 'company_id']),
      customerId: requireString(json, const ['customerId', 'customer_id']),
      serviceTypeId: readString(json, const ['serviceTypeId', 'service_type_id']),
      title: requireString(json, const ['title']),
      category: category,
      location: readString(json, const ['location']) ?? '',
      lastInspectionDate: readDateTime(
            json,
            const ['lastInspectionDate', 'last_inspection_date'],
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      nextInspectionDate: readDateTime(
            json,
            const ['nextInspectionDate', 'next_inspection_date'],
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      recurrenceMonths: readInt(
            json,
            const ['recurrenceMonths', 'recurrence_months'],
          ) ??
          12,
      notes: readString(json, const ['notes']) ?? '',
      contacted: readBool(json, const ['contacted']) ?? false,
      operationalStatus: readString(
            json,
            const ['operationalStatus', 'operational_status'],
          ) ??
          OperationalStatus.scheduled,
      assignedUserId:
          readString(json, const ['assignedUserId', 'assigned_user_id']),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  /// Local SharedPreferences format (camelCase) — keeps MVP compatibility.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'title': title,
      'category': category,
      'location': location,
      'lastInspectionDate': lastInspectionDate.toIso8601String(),
      'nextInspectionDate': nextInspectionDate.toIso8601String(),
      'recurrenceMonths': recurrenceMonths,
      'notes': notes,
      'contacted': contacted,
      if (companyId != null) 'companyId': companyId,
      if (serviceTypeId != null) 'serviceTypeId': serviceTypeId,
      if (operationalStatus != OperationalStatus.scheduled)
        'operationalStatus': operationalStatus,
      if (assignedUserId != null) 'assignedUserId': assignedUserId,
    };
  }

  /// Payload aligned with Supabase `service_revisions` columns.
  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      if (companyId != null) 'company_id': companyId,
      'customer_id': customerId,
      if (serviceTypeId != null) 'service_type_id': serviceTypeId,
      'title': title,
      'location': location,
      'last_inspection_date': lastInspectionDate.toIso8601String().split('T').first,
      'next_inspection_date': nextInspectionDate.toIso8601String().split('T').first,
      'recurrence_months': recurrenceMonths,
      'notes': notes,
      'contacted': contacted,
      'operational_status': operationalStatus,
      'assigned_user_id': assignedUserId,
    };
  }

  ServiceRevision copyWith({
    String? id,
    String? companyId,
    String? customerId,
    String? serviceTypeId,
    String? title,
    String? category,
    String? location,
    DateTime? lastInspectionDate,
    DateTime? nextInspectionDate,
    int? recurrenceMonths,
    String? notes,
    bool? contacted,
    String? operationalStatus,
    String? assignedUserId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ServiceRevision(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      customerId: customerId ?? this.customerId,
      serviceTypeId: serviceTypeId ?? this.serviceTypeId,
      title: title ?? this.title,
      category: category ?? this.category,
      location: location ?? this.location,
      lastInspectionDate: lastInspectionDate ?? this.lastInspectionDate,
      nextInspectionDate: nextInspectionDate ?? this.nextInspectionDate,
      recurrenceMonths: recurrenceMonths ?? this.recurrenceMonths,
      notes: notes ?? this.notes,
      contacted: contacted ?? this.contacted,
      operationalStatus: operationalStatus ?? this.operationalStatus,
      assignedUserId: assignedUserId ?? this.assignedUserId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
