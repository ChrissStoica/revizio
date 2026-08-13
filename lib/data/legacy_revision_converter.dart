import '../core/utils/date_math.dart';
import '../models/inspection_operational_status.dart';
import '../models/service_inspection.dart';
import '../models/service_revision.dart';
import '../models/tracked_service.dart';

/// Converts legacy flat [ServiceRevision] rows into tracked service + inspections.
class LegacyRevisionConverter {
  const LegacyRevisionConverter._();

  static ({
    List<TrackedService> services,
    List<ServiceInspection> inspections,
  }) fromRevisions(List<ServiceRevision> revisions) {
    final services = <TrackedService>[];
    final inspections = <ServiceInspection>[];

    for (final r in revisions) {
      services.add(
        TrackedService(
          id: r.id,
          companyId: r.companyId,
          customerId: r.customerId,
          serviceTypeId: r.serviceTypeId,
          serviceTypeName: r.category,
          title: r.title,
          location: r.location,
          recurrenceMonths: r.recurrenceMonths,
          notificationDays: 30,
          notes: r.notes,
          active: true,
          createdAt: r.createdAt,
          updatedAt: r.updatedAt,
        ),
      );

      final last = dateOnly(r.lastInspectionDate);
      final next = dateOnly(r.nextInspectionDate);
      if (last.isBefore(next)) {
        inspections.add(
          ServiceInspection(
            id: '${r.id}-hist',
            companyId: r.companyId,
            trackedServiceId: r.id,
            dueDate: last,
            completedDate: last,
            status: InspectionOperationalStatus.completed,
            notes: r.notes,
            createdAt: r.createdAt,
            updatedAt: r.updatedAt,
          ),
        );
      }

      inspections.add(
        ServiceInspection(
          id: '${r.id}-cur',
          companyId: r.companyId,
          trackedServiceId: r.id,
          dueDate: next,
          completedDate: r.operationalStatus == OperationalStatus.completed
              ? last
              : null,
          status: _mapStatus(r),
          contactedAt: r.contacted
              ? (r.updatedAt ?? DateTime.now().toUtc())
              : null,
          notes: r.notes,
          createdAt: r.createdAt,
          updatedAt: r.updatedAt,
        ),
      );
    }

    return (services: services, inspections: inspections);
  }

  static InspectionOperationalStatus _mapStatus(ServiceRevision r) {
    if (r.operationalStatus == OperationalStatus.cancelled) {
      return InspectionOperationalStatus.cancelled;
    }
    if (r.operationalStatus == OperationalStatus.completed) {
      return InspectionOperationalStatus.completed;
    }
    if (r.contacted) return InspectionOperationalStatus.contacted;
    return InspectionOperationalStatus.toContact;
  }
}
