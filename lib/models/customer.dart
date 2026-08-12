class Customer {
  const Customer({
    required this.id,
    required this.companyName,
    required this.contactName,
    required this.phone,
    required this.email,
    required this.address,
    required this.city,
  });

  final String id;
  final String companyName;
  final String contactName;
  final String phone;
  final String email;
  final String address;
  final String city;

  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: json['id'] as String,
      companyName: json['companyName'] as String,
      contactName: json['contactName'] as String,
      phone: json['phone'] as String,
      email: json['email'] as String,
      address: json['address'] as String,
      city: json['city'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'companyName': companyName,
      'contactName': contactName,
      'phone': phone,
      'email': email,
      'address': address,
      'city': city,
    };
  }

  Customer copyWith({
    String? id,
    String? companyName,
    String? contactName,
    String? phone,
    String? email,
    String? address,
    String? city,
  }) {
    return Customer(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      contactName: contactName ?? this.contactName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      city: city ?? this.city,
    );
  }
}
