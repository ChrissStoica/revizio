import 'json_readers.dart';

class ProviderCoverageArea {
  const ProviderCoverageArea({
    required this.id,
    required this.companyId,
    required this.providerProfileId,
    this.city = '',
    this.county = '',
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String providerProfileId;
  final String city;
  final String county;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get label {
    final parts = [
      if (city.trim().isNotEmpty) city.trim(),
      if (county.trim().isNotEmpty) county.trim(),
    ];
    return parts.join(', ');
  }

  factory ProviderCoverageArea.fromJson(Map<String, dynamic> json) {
    return ProviderCoverageArea(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      providerProfileId: requireString(
        json,
        const ['providerProfileId', 'provider_profile_id'],
      ),
      city: readString(json, const ['city']) ?? '',
      county: readString(json, const ['county']) ?? '',
      notes: readString(json, const ['notes']) ?? '',
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      'company_id': companyId,
      'provider_profile_id': providerProfileId,
      'city': city,
      'county': county,
      'notes': notes,
    };
  }

  Map<String, dynamic> toJson() => toSupabaseJson(includeId: true);

  ProviderCoverageArea copyWith({
    String? city,
    String? county,
    String? notes,
  }) {
    return ProviderCoverageArea(
      id: id,
      companyId: companyId,
      providerProfileId: providerProfileId,
      city: city ?? this.city,
      county: county ?? this.county,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
