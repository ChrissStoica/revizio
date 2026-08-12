import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/supabase/supabase_config.dart';
import '../data/customers_repository.dart';
import '../data/local_data_migration.dart';
import '../data/local_store.dart';
import '../data/revisions_repository.dart';
import '../data/service_types_repository.dart';
import '../models/customer.dart';
import '../models/service_revision.dart';
import 'auth_providers.dart';

/// Must be overridden in [main] (and tests) with a ready [LocalStore].
final localStoreProvider = Provider<LocalStore>((ref) {
  throw StateError(
    'localStoreProvider must be overridden with LocalStore.create()',
  );
});

final customersRepositoryProvider = Provider<CustomersRepository>((ref) {
  return CustomersRepository();
});

final revisionsRepositoryProvider = Provider<RevisionsRepository>((ref) {
  return RevisionsRepository();
});

final serviceTypesRepositoryProvider = Provider<ServiceTypesRepository>((ref) {
  return ServiceTypesRepository();
});

class AppState {
  const AppState({
    required this.customers,
    required this.revisions,
    this.loading = false,
    this.saving = false,
    this.errorMessage,
    this.migrationMessage,
    this.usesCloud = false,
  });

  final List<Customer> customers;
  final List<ServiceRevision> revisions;
  final bool loading;
  final bool saving;
  final String? errorMessage;
  final String? migrationMessage;
  final bool usesCloud;

  static const empty = AppState(customers: [], revisions: []);

  AppState copyWith({
    List<Customer>? customers,
    List<ServiceRevision>? revisions,
    bool? loading,
    bool? saving,
    String? errorMessage,
    String? migrationMessage,
    bool? usesCloud,
    bool clearError = false,
    bool clearMigrationMessage = false,
  }) {
    return AppState(
      customers: customers ?? this.customers,
      revisions: revisions ?? this.revisions,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      migrationMessage: clearMigrationMessage
          ? null
          : (migrationMessage ?? this.migrationMessage),
      usesCloud: usesCloud ?? this.usesCloud,
    );
  }
}

class AppStateNotifier extends Notifier<AppState> {
  var _loadGeneration = 0;

  LocalStore get _local => ref.read(localStoreProvider);
  CustomersRepository get _customersRepo =>
      ref.read(customersRepositoryProvider);
  RevisionsRepository get _revisionsRepo =>
      ref.read(revisionsRepositoryProvider);
  ServiceTypesRepository get _serviceTypesRepo =>
      ref.read(serviceTypesRepositoryProvider);

  bool get _cloudMode {
    return SupabaseConfig.isConfigured &&
        ref.read(authUserIdProvider) != null;
  }

  @override
  AppState build() {
    final cloudConfigured = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);

    if (!cloudConfigured) {
      return AppState(
        customers: _local.loadCustomers(),
        revisions: _local.loadRevisions(),
        usesCloud: false,
      );
    }

    if (userId == null) {
      return AppState.empty;
    }

    final generation = ++_loadGeneration;
    Future.microtask(() => _bootstrapCloud(generation));

    return const AppState(
      customers: [],
      revisions: [],
      loading: true,
      usesCloud: true,
    );
  }

  Future<void> _bootstrapCloud(int generation) async {
    try {
      final profile = await ref.read(authRepositoryProvider).fetchMyProfile();
      if (profile == null) {
        if (generation != _loadGeneration) return;
        state = state.copyWith(
          loading: false,
          errorMessage: 'Profilul firmei nu a fost găsit.',
          usesCloud: true,
        );
        return;
      }

      final migration = LocalDataMigration(
        localStore: _local,
        customersRepository: _customersRepo,
        revisionsRepository: _revisionsRepo,
        serviceTypesRepository: _serviceTypesRepo,
      );
      final result = await migration.migrateIfNeeded(profile.companyId);
      if (generation != _loadGeneration) return;

      String? migrationMessage;
      if (result == LocalMigrationResult.migrated) {
        migrationMessage =
            'Datele locale au fost importate în contul firmei tale.';
      }

      final customers = await _customersRepo.list();
      final revisions = await _revisionsRepo.list();
      if (generation != _loadGeneration) return;

      state = AppState(
        customers: customers,
        revisions: revisions,
        loading: false,
        usesCloud: true,
        migrationMessage: migrationMessage,
      );
    } catch (e) {
      if (generation != _loadGeneration) return;
      state = state.copyWith(
        loading: false,
        usesCloud: true,
        errorMessage: mapAppErrorToMessage(e),
      );
    }
  }

  Future<void> refresh() async {
    if (!_cloudMode) {
      state = AppState(
        customers: _local.loadCustomers(),
        revisions: _local.loadRevisions(),
        usesCloud: false,
      );
      return;
    }
    final generation = ++_loadGeneration;
    state = state.copyWith(loading: true, clearError: true);
    await _bootstrapCloud(generation);
  }

  Future<void> addCustomer(Customer customer) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final created = await _customersRepo.create(
          companyId: companyId,
          draft: customer,
        );
        state = state.copyWith(
          customers: [...state.customers, created],
        );
      } else {
        final next = state.copyWith(
          customers: [...state.customers, customer],
        );
        state = next;
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  Future<void> updateCustomer(Customer customer) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final updated = await _customersRepo.update(customer);
        state = state.copyWith(
          customers: [
            for (final c in state.customers)
              if (c.id == updated.id) updated else c,
          ],
        );
      } else {
        final next = state.copyWith(
          customers: [
            for (final c in state.customers)
              if (c.id == customer.id) customer else c,
          ],
        );
        state = next;
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  Future<void> deleteCustomer(String customerId) async {
    await _runMutation(() async {
      if (_cloudMode) {
        await _customersRepo.delete(customerId);
      }
      final next = state.copyWith(
        customers: [
          for (final c in state.customers)
            if (c.id != customerId) c,
        ],
        revisions: [
          for (final r in state.revisions)
            if (r.customerId != customerId) r,
        ],
      );
      state = next;
      if (!_cloudMode) {
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  Future<void> addRevision(ServiceRevision revision) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final created = await _revisionsRepo.create(
          companyId: companyId,
          draft: revision,
        );
        state = state.copyWith(
          revisions: [...state.revisions, created],
        );
      } else {
        final next = state.copyWith(
          revisions: [...state.revisions, revision],
        );
        state = next;
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  Future<void> updateRevision(ServiceRevision revision) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final updated = await _revisionsRepo.update(
          companyId: companyId,
          revision: revision,
        );
        state = state.copyWith(
          revisions: [
            for (final r in state.revisions)
              if (r.id == updated.id) updated else r,
          ],
        );
      } else {
        final next = state.copyWith(
          revisions: [
            for (final r in state.revisions)
              if (r.id == revision.id) revision else r,
          ],
        );
        state = next;
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  Future<void> deleteRevision(String revisionId) async {
    await _runMutation(() async {
      if (_cloudMode) {
        await _revisionsRepo.delete(revisionId);
      }
      final next = state.copyWith(
        revisions: [
          for (final r in state.revisions)
            if (r.id != revisionId) r,
        ],
      );
      state = next;
      if (!_cloudMode) {
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  Future<void> markRevisionContacted(String revisionId) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final updated = await _revisionsRepo.markContacted(revisionId);
        state = state.copyWith(
          revisions: [
            for (final r in state.revisions)
              if (r.id == updated.id) updated else r,
          ],
        );
      } else {
        final next = state.copyWith(
          revisions: [
            for (final r in state.revisions)
              if (r.id == revisionId) r.copyWith(contacted: true) else r,
          ],
        );
        state = next;
        await _local.saveAll(
          customers: next.customers,
          revisions: next.revisions,
        );
      }
    });
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void clearMigrationMessage() {
    state = state.copyWith(clearMigrationMessage: true);
  }

  Future<String> _requireCompanyId() async {
    final profile = await ref.read(authRepositoryProvider).fetchMyProfile();
    final id = profile?.companyId;
    if (id == null || id.isEmpty) {
      throw StateError('Missing company profile');
    }
    return id;
  }

  Future<void> _runMutation(Future<void> Function() action) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      await action();
      state = state.copyWith(saving: false);
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAppErrorToMessage(e),
      );
      rethrow;
    }
  }

  Customer? customerById(String id) {
    try {
      return state.customers.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  List<ServiceRevision> revisionsForCustomer(String customerId) {
    return state.revisions
        .where((r) => r.customerId == customerId)
        .toList(growable: false);
  }
}

final appStateProvider =
    NotifierProvider<AppStateNotifier, AppState>(AppStateNotifier.new);

final customersProvider = Provider<List<Customer>>((ref) {
  return ref.watch(appStateProvider).customers;
});

final revisionsProvider = Provider<List<ServiceRevision>>((ref) {
  return ref.watch(appStateProvider).revisions;
});

final businessLoadingProvider = Provider<bool>((ref) {
  return ref.watch(appStateProvider).loading;
});

final businessErrorProvider = Provider<String?>((ref) {
  return ref.watch(appStateProvider).errorMessage;
});

final customerByIdProvider = Provider.family<Customer?, String>((ref, id) {
  final customers = ref.watch(customersProvider);
  try {
    return customers.firstWhere((c) => c.id == id);
  } catch (_) {
    return null;
  }
});

final revisionsForCustomerProvider =
    Provider.family<List<ServiceRevision>, String>((ref, customerId) {
  return ref
      .watch(revisionsProvider)
      .where((r) => r.customerId == customerId)
      .toList(growable: false);
});
