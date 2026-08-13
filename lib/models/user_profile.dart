import 'json_readers.dart';
import 'user_role.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.companyId,
    required this.fullName,
    required this.role,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String fullName;
  final UserRole role;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final roleRaw = readString(json, const ['role']) ?? UserRole.operator.dbValue;
    return UserProfile(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      fullName: requireString(json, const ['fullName', 'full_name']),
      role: UserRole.fromDb(roleRaw),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = true}) {
    return {
      if (includeId) 'id': id,
      'company_id': companyId,
      'full_name': fullName,
      'role': role.dbValue,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'full_name': fullName,
      'role': role.dbValue,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? id,
    String? companyId,
    String? fullName,
    UserRole? role,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
