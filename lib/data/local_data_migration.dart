import 'customers_repository.dart';
import 'local_store.dart';
import 'revisions_repository.dart';
import 'service_types_repository.dart';

/// One-time import of SharedPreferences customers/revisions into Supabase.
///
/// Runs only when:
/// - cloud company has **zero** customers and revisions
/// - local store has business data
/// - migration flag for that company is not set
///
/// Idempotent: if cloud already has data, marks migrated without importing.
/// On partial failure, does **not** set the success flag.
class LocalDataMigration {
  LocalDataMigration({
    required this.localStore,
    required this.customersRepository,
    required this.revisionsRepository,
    required this.serviceTypesRepository,
  });

  final LocalStore localStore;
  final CustomersRepository customersRepository;
  final RevisionsRepository revisionsRepository;
  final ServiceTypesRepository serviceTypesRepository;

  Future<LocalMigrationResult> migrateIfNeeded(String companyId) async {
    if (localStore.isCloudMigrationDone(companyId)) {
      return LocalMigrationResult.skippedAlreadyDone;
    }

    final cloudCustomerCount = await customersRepository.count();
    final cloudRevisionCount = await revisionsRepository.count();
    if (cloudCustomerCount > 0 || cloudRevisionCount > 0) {
      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.skippedCloudHasData;
    }

    if (!localStore.hasPersistedBusinessData) {
      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.skippedNoLocalData;
    }

    final localCustomers = localStore.loadCustomersRaw();
    final localRevisions = localStore.loadRevisionsRaw();
    if (localCustomers.isEmpty && localRevisions.isEmpty) {
      await localStore.markCloudMigrationDone(companyId);
      return LocalMigrationResult.skippedNoLocalData;
    }

    try {
      final idMap = <String, String>{};

      for (final local in localCustomers) {
        final created = await customersRepository.create(
          companyId: companyId,
          draft: local.copyWith(companyId: companyId),
        );
        idMap[local.id] = created.id;
      }

      for (final local in localRevisions) {
        final mappedCustomerId = idMap[local.customerId];
        if (mappedCustomerId == null) {
          // Orphan local revision — skip rather than fail whole migration.
          continue;
        }
        await revisionsRepository.create(
          companyId: companyId,
          draft: local.copyWith(
            companyId: companyId,
            customerId: mappedCustomerId,
            serviceTypeId: null,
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
