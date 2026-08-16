import '../core/contracts/service_contract_rules.dart';
import 'json_readers.dart';

class ServiceContract {
  const ServiceContract({
    required this.id,
    required this.beneficiaryCompanyId,
    required this.providerCompanyId,
    required this.title,
    required this.startDate,
    required this.status,
    required this.renewalMode,
    this.locationId,
    this.beneficiaryServiceTypeId,
    this.trackedServiceId,
    this.referenceCode = '',
    this.endDate,
    this.renewalMonths,
    this.notes = '',
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.activatedAt,
    this.terminatedAt,
    this.providerDisplayName = '',
    this.beneficiaryDisplayName = '',
  });

  final String id;
  final String beneficiaryCompanyId;
  final String providerCompanyId;
  final String? locationId;
  final String? beneficiaryServiceTypeId;
  final String? trackedServiceId;
  final String referenceCode;
  final String title;
  final DateTime startDate;
  final DateTime? endDate;
  final ContractRenewalMode renewalMode;
  final int? renewalMonths;
  final ServiceContractStatus status;
  final String notes;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? activatedAt;
  final DateTime? terminatedAt;

  /// Optional display fields (not written).
  final String providerDisplayName;
  final String beneficiaryDisplayName;

  ContractLifecycle lifecycle({DateTime? today}) => resolveContractLifecycle(
        status: status,
        startDate: startDate,
        endDate: endDate,
        today: today,
      );

  DateTime? get renewalHintDate => nextRenewalDisplayDate(
        mode: renewalMode,
        startDate: startDate,
        endDate: endDate,
        renewalMonths: renewalMonths,
      );

  factory ServiceContract.fromJson(Map<String, dynamic> json) {
    return ServiceContract(
      id: requireString(json, const ['id']),
      beneficiaryCompanyId: requireString(
        json,
        const ['beneficiaryCompanyId', 'beneficiary_company_id'],
      ),
      providerCompanyId: requireString(
        json,
        const ['providerCompanyId', 'provider_company_id'],
      ),
      locationId: readString(json, const ['locationId', 'location_id']),
      beneficiaryServiceTypeId: readString(
        json,
        const ['beneficiaryServiceTypeId', 'beneficiary_service_type_id'],
      ),
      trackedServiceId: readString(
        json,
        const ['trackedServiceId', 'tracked_service_id'],
      ),
      referenceCode:
          readString(json, const ['referenceCode', 'reference_code']) ?? '',
      title: requireString(json, const ['title']),
      startDate: readDateTime(json, const ['startDate', 'start_date']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      endDate: readDateTime(json, const ['endDate', 'end_date']),
      renewalMode: ContractRenewalMode.fromDb(
        readString(json, const ['renewalMode', 'renewal_mode']),
      ),
      renewalMonths: readInt(json, const ['renewalMonths', 'renewal_months']),
      status: ServiceContractStatus.fromDb(readString(json, const ['status'])),
      notes: readString(json, const ['notes']) ?? '',
      createdBy: readString(json, const ['createdBy', 'created_by']),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
      activatedAt: readDateTime(json, const ['activatedAt', 'activated_at']),
      terminatedAt:
          readDateTime(json, const ['terminatedAt', 'terminated_at']),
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

  Map<String, dynamic> toJson() => {
        'id': id,
        'beneficiary_company_id': beneficiaryCompanyId,
        'provider_company_id': providerCompanyId,
        'location_id': locationId,
        'beneficiary_service_type_id': beneficiaryServiceTypeId,
        'tracked_service_id': trackedServiceId,
        'reference_code': referenceCode,
        'title': title,
        'start_date': startDate.toIso8601String().split('T').first,
        'end_date': endDate?.toIso8601String().split('T').first,
        'renewal_mode': renewalMode.dbValue,
        'renewal_months': renewalMonths,
        'status': status.dbValue,
        'notes': notes,
      };

  ServiceContract copyWith({
    String? providerDisplayName,
    String? beneficiaryDisplayName,
  }) {
    return ServiceContract(
      id: id,
      beneficiaryCompanyId: beneficiaryCompanyId,
      providerCompanyId: providerCompanyId,
      title: title,
      startDate: startDate,
      status: status,
      renewalMode: renewalMode,
      locationId: locationId,
      beneficiaryServiceTypeId: beneficiaryServiceTypeId,
      trackedServiceId: trackedServiceId,
      referenceCode: referenceCode,
      endDate: endDate,
      renewalMonths: renewalMonths,
      notes: notes,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt,
      activatedAt: activatedAt,
      terminatedAt: terminatedAt,
      providerDisplayName: providerDisplayName ?? this.providerDisplayName,
      beneficiaryDisplayName:
          beneficiaryDisplayName ?? this.beneficiaryDisplayName,
    );
  }
}

/// Active/draft contract for a tracked service, if any.
ServiceContract? activeContractForTrackedService({
  required Iterable<ServiceContract> items,
  required String trackedServiceId,
}) {
  ServiceContract? best;
  for (final c in items) {
    if (c.trackedServiceId != trackedServiceId) continue;
    if (c.status != ServiceContractStatus.active &&
        c.status != ServiceContractStatus.draft) {
      continue;
    }
    if (best == null) {
      best = c;
      continue;
    }
    if (c.status == ServiceContractStatus.active &&
        best.status != ServiceContractStatus.active) {
      best = c;
    }
  }
  return best;
}
