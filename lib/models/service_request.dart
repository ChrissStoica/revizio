import '../core/service_requests/service_request_status.dart';
import 'json_readers.dart';

class ServiceRequest {
  const ServiceRequest({
    required this.id,
    required this.beneficiaryCompanyId,
    required this.providerCompanyId,
    required this.trackedServiceId,
    required this.serviceInspectionId,
    required this.requestedAt,
    required this.status,
    this.locationId,
    this.beneficiaryServiceTypeId,
    this.proposedAt,
    this.beneficiaryMessage = '',
    this.providerMessage = '',
    this.serviceTitle = '',
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.acceptedAt,
    this.rejectedAt,
    this.cancelledAt,
    this.completedAt,
    this.providerDisplayName = '',
    this.beneficiaryDisplayName = '',
  });

  final String id;
  final String beneficiaryCompanyId;
  final String providerCompanyId;
  final String trackedServiceId;
  final String serviceInspectionId;
  final String? locationId;
  final String? beneficiaryServiceTypeId;
  final ServiceRequestStatus status;
  final DateTime requestedAt;
  final DateTime? proposedAt;
  final String beneficiaryMessage;
  final String providerMessage;
  final String serviceTitle;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? acceptedAt;
  final DateTime? rejectedAt;
  final DateTime? cancelledAt;
  final DateTime? completedAt;

  /// Optional UI-only names (not persisted).
  final String providerDisplayName;
  final String beneficiaryDisplayName;

  DateTime get effectiveScheduleAt => proposedAt ?? requestedAt;

  factory ServiceRequest.fromJson(Map<String, dynamic> json) {
    return ServiceRequest(
      id: requireString(json, const ['id']),
      beneficiaryCompanyId: requireString(
        json,
        const ['beneficiaryCompanyId', 'beneficiary_company_id'],
      ),
      providerCompanyId: requireString(
        json,
        const ['providerCompanyId', 'provider_company_id'],
      ),
      trackedServiceId: requireString(
        json,
        const ['trackedServiceId', 'tracked_service_id'],
      ),
      serviceInspectionId: requireString(
        json,
        const ['serviceInspectionId', 'service_inspection_id'],
      ),
      locationId: readString(json, const ['locationId', 'location_id']),
      beneficiaryServiceTypeId: readString(
        json,
        const ['beneficiaryServiceTypeId', 'beneficiary_service_type_id'],
      ),
      status: ServiceRequestStatus.fromDb(readString(json, const ['status'])),
      requestedAt: readDateTime(json, const ['requestedAt', 'requested_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      proposedAt: readDateTime(json, const ['proposedAt', 'proposed_at']),
      beneficiaryMessage: readString(
            json,
            const ['beneficiaryMessage', 'beneficiary_message'],
          ) ??
          '',
      providerMessage: readString(
            json,
            const ['providerMessage', 'provider_message'],
          ) ??
          '',
      serviceTitle:
          readString(json, const ['serviceTitle', 'service_title']) ?? '',
      createdBy: readString(json, const ['createdBy', 'created_by']),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
      acceptedAt: readDateTime(json, const ['acceptedAt', 'accepted_at']),
      rejectedAt: readDateTime(json, const ['rejectedAt', 'rejected_at']),
      cancelledAt: readDateTime(json, const ['cancelledAt', 'cancelled_at']),
      completedAt: readDateTime(json, const ['completedAt', 'completed_at']),
      providerDisplayName: readString(
            json,
            const ['providerDisplayName', 'provider_display_name'],
          ) ??
          '',
      beneficiaryDisplayName: readString(
            json,
            const ['beneficiaryDisplayName', 'beneficiary_display_name'],
          ) ??
          '',
    );
  }

  ServiceRequest copyWith({
    String? providerDisplayName,
    String? beneficiaryDisplayName,
  }) {
    return ServiceRequest(
      id: id,
      beneficiaryCompanyId: beneficiaryCompanyId,
      providerCompanyId: providerCompanyId,
      trackedServiceId: trackedServiceId,
      serviceInspectionId: serviceInspectionId,
      locationId: locationId,
      beneficiaryServiceTypeId: beneficiaryServiceTypeId,
      status: status,
      requestedAt: requestedAt,
      proposedAt: proposedAt,
      beneficiaryMessage: beneficiaryMessage,
      providerMessage: providerMessage,
      serviceTitle: serviceTitle,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt,
      acceptedAt: acceptedAt,
      rejectedAt: rejectedAt,
      cancelledAt: cancelledAt,
      completedAt: completedAt,
      providerDisplayName: providerDisplayName ?? this.providerDisplayName,
      beneficiaryDisplayName:
          beneficiaryDisplayName ?? this.beneficiaryDisplayName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'beneficiary_company_id': beneficiaryCompanyId,
      'provider_company_id': providerCompanyId,
      'tracked_service_id': trackedServiceId,
      'service_inspection_id': serviceInspectionId,
      'location_id': locationId,
      'beneficiary_service_type_id': beneficiaryServiceTypeId,
      'status': status.dbValue,
      'requested_at': requestedAt.toUtc().toIso8601String(),
      'proposed_at': proposedAt?.toUtc().toIso8601String(),
      'beneficiary_message': beneficiaryMessage,
      'provider_message': providerMessage,
      'service_title': serviceTitle,
    };
  }
}

/// Active request for an inspection+provider pair, if any.
ServiceRequest? activeRequestFor({
  required Iterable<ServiceRequest> items,
  required String inspectionId,
  required String providerCompanyId,
}) {
  for (final item in items) {
    if (item.serviceInspectionId == inspectionId &&
        item.providerCompanyId == providerCompanyId &&
        item.status.isActive) {
      return item;
    }
  }
  return null;
}
