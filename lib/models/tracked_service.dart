import 'json_readers.dart';
import 'location.dart';

/// Recurring service followed for a customer (provider) or own location (beneficiary).
class TrackedService {
  const TrackedService({
    required this.id,
    required this.title,
    required this.location,
    required this.recurrenceMonths,
    this.customerId,
    this.companyId,
    this.serviceTypeId,
    this.serviceTypeName = '',
    this.locationId,
    this.locationName = '',
    this.notificationDays = 30,
    this.notes = '',
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? companyId;

  /// Provider CRM customer. Null for beneficiary-owned (self) services.
  final String? customerId;
  final String? serviceTypeId;

  /// Display name from join / local category fallback.
  final String serviceTypeName;
  final String title;

  /// Free-text site detail (client site / room / building).
  final String location;

  /// FK to company [locations] row.
  final String? locationId;

  /// Display name from join / local lookup.
  final String locationName;
  final int recurrenceMonths;
  final int notificationDays;
  final String notes;
  final bool active;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Beneficiary-owned obligation (no CRM customer).
  bool get isOwnObligation => customerId == null || customerId!.isEmpty;

  factory TrackedService.fromJson(Map<String, dynamic> json) {
    String typeName = readString(json, const ['serviceTypeName', 'category']) ?? '';
    final nestedType = json['service_types'];
    if (typeName.isEmpty && nestedType is Map<String, dynamic>) {
      typeName = readString(nestedType, const ['name']) ?? '';
    }

    String locName = readString(json, const ['locationName']) ?? '';
    final nestedLoc = json['locations'];
    if (locName.isEmpty && nestedLoc is Map<String, dynamic>) {
      locName = readString(nestedLoc, const ['name']) ?? '';
    }

    return TrackedService(
      id: requireString(json, const ['id']),
      companyId: readString(json, const ['companyId', 'company_id']),
      customerId: readString(json, const ['customerId', 'customer_id']),
      serviceTypeId: readString(json, const ['serviceTypeId', 'service_type_id']),
      serviceTypeName: typeName,
      title: requireString(json, const ['title']),
      location: readString(json, const ['location']) ?? '',
      locationId: readString(json, const ['locationId', 'location_id']),
      locationName: locName,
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
      'title': title,
      'location': location,
      'recurrenceMonths': recurrenceMonths,
      'notificationDays': notificationDays,
      'notes': notes,
      'active': active,
      if (customerId != null) 'customerId': customerId,
      if (companyId != null) 'companyId': companyId,
      if (serviceTypeId != null) 'serviceTypeId': serviceTypeId,
      if (serviceTypeName.isNotEmpty) 'serviceTypeName': serviceTypeName,
      if (locationId != null) 'locationId': locationId,
      if (locationName.isNotEmpty) 'locationName': locationName,
    };
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      if (companyId != null) 'company_id': companyId,
      'customer_id': customerId,
      if (serviceTypeId != null) 'service_type_id': serviceTypeId,
      if (locationId != null) 'location_id': locationId,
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
    String? locationId,
    String? locationName,
    int? recurrenceMonths,
    int? notificationDays,
    String? notes,
    bool? active,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearCustomerId = false,
    bool clearLocationId = false,
  }) {
    return TrackedService(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      customerId: clearCustomerId ? null : (customerId ?? this.customerId),
      serviceTypeId: serviceTypeId ?? this.serviceTypeId,
      serviceTypeName: serviceTypeName ?? this.serviceTypeName,
      title: title ?? this.title,
      location: location ?? this.location,
      locationId: clearLocationId ? null : (locationId ?? this.locationId),
      locationName: locationName ?? this.locationName,
      recurrenceMonths: recurrenceMonths ?? this.recurrenceMonths,
      notificationDays: notificationDays ?? this.notificationDays,
      notes: notes ?? this.notes,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Deep link to service detail (provider CRM vs beneficiary location).
String trackedServiceDetailPath(TrackedService service) {
  final customerId = service.customerId;
  if (customerId != null && customerId.isNotEmpty) {
    return '/customers/$customerId/services/${service.id}';
  }
  final locationId = service.locationId;
  if (locationId != null && locationId.isNotEmpty) {
    return '/locations/$locationId/services/${service.id}';
  }
  return '/revisions';
}

/// UI label: company location name + optional site detail.
String trackedServiceLocationLabel(
  TrackedService service, {
  Iterable<CompanyLocation>? companyLocations,
}) {
  var name = service.locationName.trim();
  if (name.isEmpty &&
      service.locationId != null &&
      companyLocations != null) {
    for (final loc in companyLocations) {
      if (loc.id == service.locationId) {
        name = loc.name.trim();
        break;
      }
    }
  }
  final detail = service.location.trim();
  if (name.isNotEmpty && detail.isNotEmpty) {
    return '$name · $detail';
  }
  if (name.isNotEmpty) return name;
  if (detail.isNotEmpty) return detail;
  return '';
}
