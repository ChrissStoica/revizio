import '../models/service_inspection.dart';
import 'customers_repository.dart';
import 'legacy_revision_converter.dart';
import 'local_store.dart';
import 'service_inspections_repository.dart';
import 'service_types_repository.dart';
import 'tracked_services_repository.dart';

/// One-time import of SharedPreferences business data into Supabase.
///
/// Prefers tracked services + inspections. Falls back to converting legacy
/// `service_revisions` keys when the new keys are empty.
///
/// Runs only when cloud company has **zero** customers / tracked services /
/// inspections, local store has data, and the migration flag is unset.
class LocalDataMigration {
  LocalDataMigration({
    required this.localStore,
    required this.customersRepository,
    required this.trackedServicesRepository,
    required this.inspectionsRepository,
    required this.serviceTypesRepository,
  });

  final LocalStore localStore;
  final CustomersRepository customersRepository;
  final TrackedServicesRepository trackedServicesRepository;
  final ServiceInspectionsRepository inspectionsRepository;
  final ServiceTypesRepository serviceTypesRepository;

  Future<LocalMigrationResult> migrateIfNeeded(String companyId) async {
    if (localStore.isCloudMigrationDone(companyId)) {
      return LocalMigrationResult.skippedAlreadyDone;
    }

    final cloudCustomerCount = await customersRepository.count();
    final cloudTrackedCount = await trackedServicesRepository.count();
    final cloudInspectionCount = await inspectionsRepository.count();
    if (cloudCustomerCount > 0 ||
        cloudTrackedCount > 0 ||
        cloudInspectionCount > 0) {
      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.skippedCloudHasData;
    }

    if (!localStore.hasPersistedBusinessData) {
      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.skippedNoLocalData;
    }

    final localCustomers = localStore.loadCustomersRaw();
    var localServices = localStore.loadTrackedServicesRaw();
    var localInspections = localStore.loadInspectionsRaw();

    if (localServices.isEmpty && localInspections.isEmpty) {
      final legacy = localStore.loadRevisionsRaw();
      if (legacy.isNotEmpty) {
        final converted = LegacyRevisionConverter.fromRevisions(legacy);
        localServices = converted.services;
        localInspections = converted.inspections;
      }
    }

    if (localCustomers.isEmpty &&
        localServices.isEmpty &&
        localInspections.isEmpty) {
      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.skippedNoLocalData;
    }

    try {
      final customerIdMap = <String, String>{};
      final serviceIdMap = <String, String>{};

      for (final local in localCustomers) {
        final created = await customersRepository.create(
          companyId: companyId,
          draft: local.copyWith(companyId: companyId),
        );
        customerIdMap[local.id] = created.id;
      }

      for (final local in localServices) {
        String? mappedCustomerId;
        final rawCustomerId = local.customerId;
        if (rawCustomerId != null && rawCustomerId.isNotEmpty) {
          mappedCustomerId = customerIdMap[rawCustomerId];
          if (mappedCustomerId == null) continue;
        }

        final created = await trackedServicesRepository.create(
          companyId: companyId,
          draft: local.copyWith(
            companyId: companyId,
            customerId: mappedCustomerId,
            serviceTypeId: null,
            clearCustomerId: mappedCustomerId == null,
          ),
        );
        serviceIdMap[local.id] = created.id;
      }

      for (final local in localInspections) {
        final mappedServiceId = serviceIdMap[local.trackedServiceId];
        if (mappedServiceId == null) continue;

        await inspectionsRepository.create(
          companyId: companyId,
          draft: ServiceInspection(
            id: local.id,
            companyId: companyId,
            trackedServiceId: mappedServiceId,
            scheduledDate: local.scheduledDate,
            completedDate: local.completedDate,
            dueDate: local.dueDate,
            status: local.status,
            contactedAt: local.contactedAt,
            contactNotes: local.contactNotes,
            notes: local.notes,
          ),
        );
      }

      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.migrated;
    } catch (e) {
      Error.throwWithStackTrace(
        StateError('migration failed: $e'),
        StackTrace.current,
      );
    }
  }
}

enum LocalMigrationResult {
  migrated,
  skippedAlreadyDone,
  skippedCloudHasData,
  skippedNoLocalData,
}
