/// Service contract domain helpers (M9).
library;

enum ServiceContractStatus {
  draft,
  active,
  expired,
  terminated;

  String get dbValue => name;

  String get labelRo {
    switch (this) {
      case ServiceContractStatus.draft:
        return 'Ciornă';
      case ServiceContractStatus.active:
        return 'Activ';
      case ServiceContractStatus.expired:
        return 'Expirat';
      case ServiceContractStatus.terminated:
        return 'Reziliat';
    }
  }

  static ServiceContractStatus fromDb(String? raw) {
    switch (raw) {
      case 'active':
        return ServiceContractStatus.active;
      case 'expired':
        return ServiceContractStatus.expired;
      case 'terminated':
        return ServiceContractStatus.terminated;
      case 'draft':
      default:
        return ServiceContractStatus.draft;
    }
  }
}

enum ContractRenewalMode {
  none,
  manual,
  automatic;

  String get dbValue => name;

  String get labelRo {
    switch (this) {
      case ContractRenewalMode.none:
        return 'Fără reînnoire';
      case ContractRenewalMode.manual:
        return 'Reînnoire manuală';
      case ContractRenewalMode.automatic:
        return 'Reînnoire automată (afișare)';
    }
  }

  static ContractRenewalMode fromDb(String? raw) {
    switch (raw) {
      case 'manual':
        return ContractRenewalMode.manual;
      case 'automatic':
        return ContractRenewalMode.automatic;
      case 'none':
      default:
        return ContractRenewalMode.none;
    }
  }
}

/// UI-facing lifecycle derived from stored status + dates.
enum ContractLifecycle {
  draft,
  active,
  expiringSoon,
  expired,
  terminated;

  String get labelRo {
    switch (this) {
      case ContractLifecycle.draft:
        return 'Ciornă';
      case ContractLifecycle.active:
        return 'Activ';
      case ContractLifecycle.expiringSoon:
        return 'Expiră în curând';
      case ContractLifecycle.expired:
        return 'Expirat';
      case ContractLifecycle.terminated:
        return 'Reziliat';
    }
  }
}

bool isValidContractDateRange(DateTime start, DateTime? end) {
  if (end == null) return true;
  final s = DateTime(start.year, start.month, start.day);
  final e = DateTime(end.year, end.month, end.day);
  return !e.isBefore(s);
}

bool isValidAutomaticRenewal({
  required ContractRenewalMode mode,
  int? renewalMonths,
}) {
  if (mode != ContractRenewalMode.automatic) return true;
  return renewalMonths != null && renewalMonths > 0;
}

DateTime? nextRenewalDisplayDate({
  required ContractRenewalMode mode,
  required DateTime startDate,
  DateTime? endDate,
  int? renewalMonths,
}) {
  if (mode == ContractRenewalMode.none) return null;
  if (endDate != null) return DateTime(endDate.year, endDate.month, endDate.day);
  if (mode == ContractRenewalMode.automatic &&
      renewalMonths != null &&
      renewalMonths > 0) {
    return DateTime(startDate.year, startDate.month + renewalMonths, startDate.day);
  }
  return null;
}

/// Prefer dates over stale active status when end_date has passed.
ContractLifecycle resolveContractLifecycle({
  required ServiceContractStatus status,
  required DateTime startDate,
  DateTime? endDate,
  DateTime? today,
  int expiringSoonDays = 30,
}) {
  if (status == ServiceContractStatus.terminated) {
    return ContractLifecycle.terminated;
  }
  if (status == ServiceContractStatus.draft) {
    return ContractLifecycle.draft;
  }

  final now = today ?? DateTime.now();
  final todayDate = DateTime(now.year, now.month, now.day);
  if (endDate != null) {
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(todayDate)) {
      return ContractLifecycle.expired;
    }
    final soon = todayDate.add(Duration(days: expiringSoonDays));
    if (!end.isAfter(soon)) {
      return ContractLifecycle.expiringSoon;
    }
  }

  if (status == ServiceContractStatus.expired) {
    return ContractLifecycle.expired;
  }
  return ContractLifecycle.active;
}

bool canBeneficiaryUpdateContract(ServiceContractStatus status) =>
    status == ServiceContractStatus.draft ||
    status == ServiceContractStatus.active;

bool canBeneficiaryActivateContract(ServiceContractStatus status) =>
    status == ServiceContractStatus.draft ||
    status == ServiceContractStatus.expired;

bool canBeneficiaryTerminateContract(ServiceContractStatus status) =>
    status == ServiceContractStatus.draft ||
    status == ServiceContractStatus.active ||
    status == ServiceContractStatus.expired;
