import 'inspection_operational_status.dart';
import 'json_readers.dart';

/// Concrete inspection / revision execution in history.
class ServiceInspection {
  const ServiceInspection({
    required this.id,
    required this.trackedServiceId,
    required this.dueDate,
    required this.status,
    this.companyId,
    this.scheduledDate,
    this.completedDate,
    this.contactedAt,
    this.contactNotes = '',
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? companyId;
  final String trackedServiceId;
  final DateTime? scheduledDate;
  final DateTime? completedDate;
  final DateTime dueDate;
  final InspectionOperationalStatus status;
  final DateTime? contactedAt;
  final String contactNotes;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ServiceInspection.fromJson(Map<String, dynamic> json) {
    return ServiceInspection(
      id: requireString(json, const ['id']),
      companyId: readString(json, const ['companyId', 'company_id']),
      trackedServiceId: requireString(
        json,
        const ['trackedServiceId', 'tracked_service_id'],
      ),
      scheduledDate: readDateTime(json, const ['scheduledDate', 'scheduled_date']),
      completedDate: readDateTime(json, const ['completedDate', 'completed_date']),
      dueDate: readDateTime(json, const ['dueDate', 'due_date']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      status: InspectionOperationalStatus.fromDb(
        readString(json, const ['status', 'operationalStatus', 'operational_status']),
      ),
      contactedAt: readDateTime(json, const ['contactedAt', 'contacted_at']),
      contactNotes: readString(json, const ['contactNotes', 'contact_notes']) ?? '',
      notes: readString(json, const ['notes']) ?? '',
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'trackedServiceId': trackedServiceId,
      'dueDate': dueDate.toIso8601String(),
      'status': status.dbValue,
      'contactNotes': contactNotes,
      'notes': notes,
      if (companyId != null) 'companyId': companyId,
      if (scheduledDate != null)
        'scheduledDate': scheduledDate!.toIso8601String(),
      if (completedDate != null)
        'completedDate': completedDate!.toIso8601String(),
      if (contactedAt != null) 'contactedAt': contactedAt!.toIso8601String(),
    };
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    String? dateOnly(DateTime? d) => d?.toIso8601String().split('T').first;

    return {
      if (includeId) 'id': id,
      if (companyId != null) 'company_id': companyId,
      'tracked_service_id': trackedServiceId,
      'scheduled_date': scheduledDate?.toUtc().toIso8601String(),
      'completed_date': dateOnly(completedDate),
      'due_date': dateOnly(dueDate),
      'status': status.dbValue,
      'contacted_at': contactedAt?.toUtc().toIso8601String(),
      'contact_notes': contactNotes,
      'notes': notes,
    };
  }

  ServiceInspection copyWith({
    String? id,
    String? companyId,
    String? trackedServiceId,
    DateTime? scheduledDate,
    DateTime? completedDate,
    DateTime? dueDate,
    InspectionOperationalStatus? status,
    DateTime? contactedAt,
    String? contactNotes,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearScheduledDate = false,
    bool clearCompletedDate = false,
    bool clearContactedAt = false,
  }) {
    return ServiceInspection(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      trackedServiceId: trackedServiceId ?? this.trackedServiceId,
      scheduledDate:
          clearScheduledDate ? null : (scheduledDate ?? this.scheduledDate),
      completedDate:
          clearCompletedDate ? null : (completedDate ?? this.completedDate),
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      contactedAt: clearContactedAt ? null : (contactedAt ?? this.contactedAt),
      contactNotes: contactNotes ?? this.contactNotes,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
