import 'json_readers.dart';

class Customer {
  const Customer({
    required this.id,
    required this.companyName,
    required this.contactName,
    required this.phone,
    required this.email,
    required this.address,
    required this.city,
    this.companyId,
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;

  /// Owning tenant company (Supabase). Optional for local MVP rows.
  final String? companyId;
  final String companyName;
  final String contactName;
  final String phone;
  final String email;
  final String address;
  final String city;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Accepts local camelCase JSON and Supabase snake_case rows.
  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: requireString(json, const ['id']),
      companyId: readString(json, const ['companyId', 'company_id']),
      companyName: requireString(json, const ['companyName', 'company_name']),
      contactName: requireString(json, const ['contactName', 'contact_name']),
      phone: readString(json, const ['phone']) ?? '',
      email: readString(json, const ['email']) ?? '',
      address: readString(json, const ['address']) ?? '',
      city: readString(json, const ['city']) ?? '',
      notes: readString(json, const ['notes']) ?? '',
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  /// Local SharedPreferences format (camelCase) — keeps MVP compatibility.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'companyName': companyName,
      'contactName': contactName,
      'phone': phone,
      'email': email,
      'address': address,
      'city': city,
      if (companyId != null) 'companyId': companyId,
      if (notes.isNotEmpty) 'notes': notes,
    };
  }

  /// Payload aligned with Supabase `customers` columns.
  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      if (companyId != null) 'company_id': companyId,
      'company_name': companyName,
      'contact_name': contactName,
      'phone': phone,
      'email': email,
      'address': address,
      'city': city,
      'notes': notes,
    };
  }

  Customer copyWith({
    String? id,
    String? companyId,
    String? companyName,
    String? contactName,
    String? phone,
    String? email,
    String? address,
    String? city,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Customer(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      companyName: companyName ?? this.companyName,
      contactName: contactName ?? this.contactName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      city: city ?? this.city,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
