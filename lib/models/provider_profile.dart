import 'json_readers.dart';

class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.companyId,
    this.displayName = '',
    this.description = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.coverageSummary = '',
    this.isPublished = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String displayName;
  final String description;
  final String phone;
  final String email;
  final String website;
  final String coverageSummary;
  final bool isPublished;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String resolvedDisplayName(String companyName) {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return companyName.trim();
  }

  factory ProviderProfile.fromJson(Map<String, dynamic> json) {
    return ProviderProfile(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      displayName: readString(json, const ['displayName', 'display_name']) ?? '',
      description: readString(json, const ['description']) ?? '',
      phone: readString(json, const ['phone']) ?? '',
      email: readString(json, const ['email']) ?? '',
      website: readString(json, const ['website']) ?? '',
      coverageSummary:
          readString(json, const ['coverageSummary', 'coverage_summary']) ?? '',
      isPublished:
          readBool(json, const ['isPublished', 'is_published']) ?? false,
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      'company_id': companyId,
      'display_name': displayName,
      'description': description,
      'phone': phone,
      'email': email,
      'website': website,
      'coverage_summary': coverageSummary,
      'is_published': isPublished,
    };
  }

  Map<String, dynamic> toJson() => toSupabaseJson(includeId: true);

  ProviderProfile copyWith({
    String? id,
    String? companyId,
    String? displayName,
    String? description,
    String? phone,
    String? email,
    String? website,
    String? coverageSummary,
    bool? isPublished,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProviderProfile(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      displayName: displayName ?? this.displayName,
      description: description ?? this.description,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      coverageSummary: coverageSummary ?? this.coverageSummary,
      isPublished: isPublished ?? this.isPublished,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
