import 'json_readers.dart';

/// Bi-company link: beneficiary need → preferred Revizio provider company.
///
/// [beneficiaryServiceTypeId] is always the **beneficiary** tenant's
/// `service_types` row — never a provider catalog ID.
class PreferredProvider {
  const PreferredProvider({
    required this.id,
    required this.beneficiaryCompanyId,
    required this.providerCompanyId,
    required this.beneficiaryServiceTypeId,
    this.locationId,
    this.active = true,
    this.notes = '',
    this.createdAt,
    this.updatedAt,
    this.providerDisplayName = '',
    this.providerCity = '',
  });

  final String id;
  final String beneficiaryCompanyId;
  final String providerCompanyId;
  final String beneficiaryServiceTypeId;
  final String? locationId;
  final bool active;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Optional display fields from join / search (not stored on write).
  final String providerDisplayName;
  final String providerCity;

  bool get isLocationSpecific =>
      locationId != null && locationId!.trim().isNotEmpty;

  factory PreferredProvider.fromJson(Map<String, dynamic> json) {
    String display = readString(
          json,
          const ['providerDisplayName', 'provider_display_name'],
        ) ??
        '';
    String city =
        readString(json, const ['providerCity', 'provider_city']) ?? '';

    final nestedCompany = json['companies'];
    if (nestedCompany is Map) {
      final map = Map<String, dynamic>.from(nestedCompany);
      if (display.isEmpty) {
        display = readString(map, const ['name']) ?? '';
      }
      if (city.isEmpty) {
        city = readString(map, const ['city']) ?? '';
      }
    }

    final nestedProfile = json['provider_profiles'];
    if (nestedProfile is Map) {
      final map = Map<String, dynamic>.from(nestedProfile);
      final profileName = readString(map, const ['display_name', 'displayName']);
      if (profileName != null && profileName.trim().isNotEmpty) {
        display = profileName.trim();
      }
      if (city.isEmpty) {
        city = readString(map, const ['coverage_summary']) ?? city;
      }
    }

    return PreferredProvider(
      id: requireString(json, const ['id']),
      beneficiaryCompanyId: requireString(
        json,
        const ['beneficiaryCompanyId', 'beneficiary_company_id'],
      ),
      providerCompanyId: requireString(
        json,
        const ['providerCompanyId', 'provider_company_id'],
      ),
      beneficiaryServiceTypeId: requireString(
        json,
        const ['beneficiaryServiceTypeId', 'beneficiary_service_type_id'],
      ),
      locationId: readString(json, const ['locationId', 'location_id']),
      active: readBool(json, const ['active']) ?? true,
      notes: readString(json, const ['notes']) ?? '',
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
      providerDisplayName: display,
      providerCity: city,
    );
  }

  Map<String, dynamic> toSupabaseInsertJson() {
    return {
      'beneficiary_company_id': beneficiaryCompanyId,
      'provider_company_id': providerCompanyId,
      'beneficiary_service_type_id': beneficiaryServiceTypeId,
      'location_id': locationId,
      'active': active,
      'notes': notes,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      ...toSupabaseInsertJson(),
      if (providerDisplayName.isNotEmpty)
        'provider_display_name': providerDisplayName,
      if (providerCity.isNotEmpty) 'provider_city': providerCity,
    };
  }

  PreferredProvider copyWith({
    String? providerCompanyId,
    String? locationId,
    bool clearLocationId = false,
    bool? active,
    String? notes,
    String? providerDisplayName,
    String? providerCity,
  }) {
    return PreferredProvider(
      id: id,
      beneficiaryCompanyId: beneficiaryCompanyId,
      providerCompanyId: providerCompanyId ?? this.providerCompanyId,
      beneficiaryServiceTypeId: beneficiaryServiceTypeId,
      locationId: clearLocationId ? null : (locationId ?? this.locationId),
      active: active ?? this.active,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt,
      providerDisplayName: providerDisplayName ?? this.providerDisplayName,
      providerCity: providerCity ?? this.providerCity,
    );
  }
}

/// Minimal public-safe identity returned by [search_providers_for_link].
class ProviderLinkCandidate {
  const ProviderLinkCandidate({
    required this.companyId,
    required this.displayName,
    this.city = '',
    this.coverageSummary = '',
    this.cui = '',
  });

  final String companyId;
  final String displayName;
  final String city;
  final String coverageSummary;
  final String cui;

  factory ProviderLinkCandidate.fromJson(Map<String, dynamic> json) {
    return ProviderLinkCandidate(
      companyId: requireString(json, const ['companyId', 'company_id']),
      displayName: requireString(json, const ['displayName', 'display_name']),
      city: readString(json, const ['city']) ?? '',
      coverageSummary:
          readString(json, const ['coverageSummary', 'coverage_summary']) ?? '',
      cui: readString(json, const ['cui']) ?? '',
    );
  }
}

/// Location-specific match first, then company-wide (null location) fallback.
PreferredProvider? resolvePreferredProvider({
  required Iterable<PreferredProvider> items,
  required String beneficiaryServiceTypeId,
  String? locationId,
}) {
  final active = items.where(
    (p) =>
        p.active &&
        p.beneficiaryServiceTypeId == beneficiaryServiceTypeId,
  );

  if (locationId != null && locationId.isNotEmpty) {
    for (final p in active) {
      if (p.locationId == locationId) return p;
    }
  }
  for (final p in active) {
    if (p.locationId == null || p.locationId!.isEmpty) return p;
  }
  return null;
}
