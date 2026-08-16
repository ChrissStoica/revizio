import 'json_readers.dart';

/// Company site / branch (tenant-scoped).
class CompanyLocation {
  const CompanyLocation({
    required this.id,
    required this.companyId,
    required this.name,
    this.address = '',
    this.city = '',
    this.notes = '',
    this.isDefault = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String name;
  final String address;
  final String city;
  final String notes;
  final bool isDefault;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory CompanyLocation.fromJson(Map<String, dynamic> json) {
    return CompanyLocation(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      name: requireString(json, const ['name']),
      address: readString(json, const ['address']) ?? '',
      city: readString(json, const ['city']) ?? '',
      notes: readString(json, const ['notes']) ?? '',
      isDefault: readBool(json, const ['isDefault', 'is_default']) ?? false,
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      'company_id': companyId,
      'name': name,
      'address': address,
      'city': city,
      'notes': notes,
      'is_default': isDefault,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'name': name,
      'address': address,
      'city': city,
      'notes': notes,
      'is_default': isDefault,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  CompanyLocation copyWith({
    String? id,
    String? companyId,
    String? name,
    String? address,
    String? city,
    String? notes,
    bool? isDefault,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CompanyLocation(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      name: name ?? this.name,
      address: address ?? this.address,
      city: city ?? this.city,
      notes: notes ?? this.notes,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
