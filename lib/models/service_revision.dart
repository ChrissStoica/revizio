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
