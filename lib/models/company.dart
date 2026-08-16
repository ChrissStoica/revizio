import 'json_readers.dart';

class Company {
  const Company({
    required this.id,
    required this.name,
    this.cui = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.city = '',
    this.isProvider = true,
    this.isBeneficiary = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String cui;
  final String phone;
  final String email;
  final String address;
  final String city;
  final bool isProvider;
  final bool isBeneficiary;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Company.fromJson(Map<String, dynamic> json) {
    return Company(
      id: requireString(json, const ['id']),
      name: requireString(json, const ['name']),
      cui: readString(json, const ['cui']) ?? '',
      phone: readString(json, const ['phone']) ?? '',
      email: readString(json, const ['email']) ?? '',
      address: readString(json, const ['address']) ?? '',
      city: readString(json, const ['city']) ?? '',
      isProvider: readBool(json, const ['isProvider', 'is_provider']) ?? true,
      isBeneficiary:
          readBool(json, const ['isBeneficiary', 'is_beneficiary']) ?? false,
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  /// Payload aligned with Supabase `companies` columns (snake_case).
  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      'name': name,
      'cui': cui,
      'phone': phone,
      'email': email,
      'address': address,
      'city': city,
      'is_provider': isProvider,
      'is_beneficiary': isBeneficiary,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'cui': cui,
      'phone': phone,
      'email': email,
      'address': address,
      'city': city,
      'is_provider': isProvider,
      'is_beneficiary': isBeneficiary,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  Company copyWith({
    String? id,
    String? name,
    String? cui,
    String? phone,
    String? email,
    String? address,
    String? city,
    bool? isProvider,
    bool? isBeneficiary,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Company(
      id: id ?? this.id,
      name: name ?? this.name,
      cui: cui ?? this.cui,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      city: city ?? this.city,
      isProvider: isProvider ?? this.isProvider,
      isBeneficiary: isBeneficiary ?? this.isBeneficiary,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
