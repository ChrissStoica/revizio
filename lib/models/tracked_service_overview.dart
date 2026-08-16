import '../core/utils/revision_status.dart';
import 'customer.dart';
import 'inspection_operational_status.dart';
import 'service_inspection.dart';
import 'tracked_service.dart';

/// UI join: tracked service + current open inspection (+ optional customer).
class TrackedServiceOverview {
  const TrackedServiceOverview({
    required this.service,
    required this.currentInspection,
    this.customer,
  });

  final TrackedService service;
  final ServiceInspection? currentInspection;
  final Customer? customer;

  DateTime? get dueDate => currentInspection?.dueDate;

  InspectionOperationalStatus? get operationalStatus =>
      currentInspection?.status;

  RevisionStatus? get temporalStatus {
    final due = dueDate;
    if (due == null) return null;
    return statusForDate(due);
  }

  int? get daysRemaining {
    final due = dueDate;
    if (due == null) return null;
    return daysRemainingUntil(due);
  }
}

/// Picks the current open inspection for a tracked service (earliest due).
ServiceInspection? currentOpenInspection(
  Iterable<ServiceInspection> inspections,
  String trackedServiceId,
) {
  final open = inspections
      .where(
        (i) => i.trackedServiceId == trackedServiceId && i.status.isOpen,
      )
      .toList()
    ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  return open.isEmpty ? null : open.first;
}

List<ServiceInspection> historyForService(
  Iterable<ServiceInspection> inspections,
  String trackedServiceId,
) {
  final list = inspections
      .where((i) => i.trackedServiceId == trackedServiceId)
      .toList()
    ..sort((a, b) {
      final byDue = b.dueDate.compareTo(a.dueDate);
      if (byDue != 0) return byDue;
      final aCompleted = a.completedDate ?? a.dueDate;
      final bCompleted = b.completedDate ?? b.dueDate;
      return bCompleted.compareTo(aCompleted);
    });
  return list;
}
