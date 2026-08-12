enum UserRole {
  admin,
  technician,
  operator;

  String get dbValue => name;

  static UserRole fromDb(String value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.operator,
    );
  }
}
