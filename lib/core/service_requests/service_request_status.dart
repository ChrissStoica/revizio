/// Service request status machine (M6).
library;

enum ServiceRequestStatus {
  sent,
  accepted,
  rejected,
  rescheduleProposed,
  cancelled,
  completed;

  String get dbValue {
    switch (this) {
      case ServiceRequestStatus.sent:
        return 'sent';
      case ServiceRequestStatus.accepted:
        return 'accepted';
      case ServiceRequestStatus.rejected:
        return 'rejected';
      case ServiceRequestStatus.rescheduleProposed:
        return 'reschedule_proposed';
      case ServiceRequestStatus.cancelled:
        return 'cancelled';
      case ServiceRequestStatus.completed:
        return 'completed';
    }
  }

  String get labelRo {
    switch (this) {
      case ServiceRequestStatus.sent:
        return 'Trimisă';
      case ServiceRequestStatus.accepted:
        return 'Acceptată';
      case ServiceRequestStatus.rejected:
        return 'Refuzată';
      case ServiceRequestStatus.rescheduleProposed:
        return 'Dată propusă';
      case ServiceRequestStatus.cancelled:
        return 'Anulată';
      case ServiceRequestStatus.completed:
        return 'Finalizată';
    }
  }

  bool get isActive =>
      this == ServiceRequestStatus.sent ||
      this == ServiceRequestStatus.rescheduleProposed ||
      this == ServiceRequestStatus.accepted;

  bool get isTerminal =>
      this == ServiceRequestStatus.rejected ||
      this == ServiceRequestStatus.cancelled ||
      this == ServiceRequestStatus.completed;

  static ServiceRequestStatus fromDb(String? raw) {
    switch (raw) {
      case 'accepted':
        return ServiceRequestStatus.accepted;
      case 'rejected':
        return ServiceRequestStatus.rejected;
      case 'reschedule_proposed':
        return ServiceRequestStatus.rescheduleProposed;
      case 'cancelled':
        return ServiceRequestStatus.cancelled;
      case 'completed':
        return ServiceRequestStatus.completed;
      case 'sent':
      default:
        return ServiceRequestStatus.sent;
    }
  }
}

enum ServiceRequestActor { beneficiary, provider }

/// Returns true if [actor] may apply [to] from [from].
bool canTransitionServiceRequest({
  required ServiceRequestStatus from,
  required ServiceRequestStatus to,
  required ServiceRequestActor actor,
}) {
  switch (to) {
    case ServiceRequestStatus.accepted:
      if (from == ServiceRequestStatus.sent) {
        return actor == ServiceRequestActor.provider;
      }
      if (from == ServiceRequestStatus.rescheduleProposed) {
        return actor == ServiceRequestActor.beneficiary;
      }
      return false;
    case ServiceRequestStatus.rejected:
      return actor == ServiceRequestActor.provider &&
          (from == ServiceRequestStatus.sent ||
              from == ServiceRequestStatus.rescheduleProposed);
    case ServiceRequestStatus.rescheduleProposed:
      return actor == ServiceRequestActor.provider &&
          (from == ServiceRequestStatus.sent ||
              from == ServiceRequestStatus.rescheduleProposed);
    case ServiceRequestStatus.cancelled:
      return actor == ServiceRequestActor.beneficiary &&
          (from == ServiceRequestStatus.sent ||
              from == ServiceRequestStatus.rescheduleProposed);
    case ServiceRequestStatus.completed:
      return from == ServiceRequestStatus.accepted;
    case ServiceRequestStatus.sent:
      return false;
  }
}
