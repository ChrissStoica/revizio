class ServiceRevision {
  const ServiceRevision({
    required this.id,
    required this.customerId,
    required this.title,
    required this.category,
    required this.location,
    required this.lastInspectionDate,
    required this.nextInspectionDate,
    required this.recurrenceMonths,
    this.notes = '',
    this.contacted = false,
  });

  final String id;
  final String customerId;
  final String title;
  final String category;
  final String location;
  final DateTime lastInspectionDate;
  final DateTime nextInspectionDate;
  final int recurrenceMonths;
  final String notes;
  final bool contacted;

  factory ServiceRevision.fromJson(Map<String, dynamic> json) {
    return ServiceRevision(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      location: json['location'] as String,
      lastInspectionDate: DateTime.parse(json['lastInspectionDate'] as String),
      nextInspectionDate: DateTime.parse(json['nextInspectionDate'] as String),
      recurrenceMonths: json['recurrenceMonths'] as int,
      notes: (json['notes'] as String?) ?? '',
      contacted: (json['contacted'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'title': title,
      'category': category,
      'location': location,
      'lastInspectionDate': lastInspectionDate.toIso8601String(),
      'nextInspectionDate': nextInspectionDate.toIso8601String(),
      'recurrenceMonths': recurrenceMonths,
      'notes': notes,
      'contacted': contacted,
    };
  }

  ServiceRevision copyWith({
    String? id,
    String? customerId,
    String? title,
    String? category,
    String? location,
    DateTime? lastInspectionDate,
    DateTime? nextInspectionDate,
    int? recurrenceMonths,
    String? notes,
    bool? contacted,
  }) {
    return ServiceRevision(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      title: title ?? this.title,
      category: category ?? this.category,
      location: location ?? this.location,
      lastInspectionDate: lastInspectionDate ?? this.lastInspectionDate,
      nextInspectionDate: nextInspectionDate ?? this.nextInspectionDate,
      recurrenceMonths: recurrenceMonths ?? this.recurrenceMonths,
      notes: notes ?? this.notes,
      contacted: contacted ?? this.contacted,
    );
  }
}
