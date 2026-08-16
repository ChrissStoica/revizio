import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/supabase/supabase_config.dart';
import '../core/utils/date_math.dart';
import '../data/customers_repository.dart';
import '../data/local_data_migration.dart';
import '../data/local_store.dart';
import '../data/locations_repository.dart';
import '../data/service_inspections_repository.dart';
import '../data/service_types_repository.dart';
import '../data/tracked_services_repository.dart';
import '../models/customer.dart';
import '../models/inspection_operational_status.dart';
import '../models/service_inspection.dart';
import '../models/tracked_service.dart';
import '../models/tracked_service_overview.dart';
import 'auth_providers.dart';
import 'workspace_providers.dart';

/// Must be overridden in [main] (and tests) with a ready [LocalStore].
final localStoreProvider = Provider<LocalStore>((ref) {
  throw StateError(
    'localStoreProvider must be overridden with LocalStore.create()',
  );
});

final customersRepositoryProvider = Provider<CustomersRepository>((ref) {
  return CustomersRepository();
});

final trackedServicesRepositoryProvider =
    Provider<TrackedServicesRepository>((ref) {
  return TrackedServicesRepository(
    localStore: ref.watch(localStoreProvider),
  );
});

final serviceInspectionsRepositoryProvider =
    Provider<ServiceInspectionsRepository>((ref) {
  return ServiceInspectionsRepository(
    localStore: ref.watch(localStoreProvider),
  );
});

final serviceTypesRepositoryProvider = Provider<ServiceTypesRepository>((ref) {
  return ServiceTypesRepository();
});

final locationsRepositoryProvider = Provider<LocationsRepository>((ref) {
  return LocationsRepository(
    localStore: ref.watch(localStoreProvider),
  );
});

class AppState {
  const AppState({
    required this.customers,
    required this.trackedServices,
    required this.inspections,
    this.loading = false,
    this.saving = false,
    this.errorMessage,
    this.migrationMessage,
    this.usesCloud = false,
  });

  final List<Customer> customers;
  final List<TrackedService> trackedServices;
  final List<ServiceInspection> inspections;
  final bool loading;
  final bool saving;
  final String? errorMessage;
  final String? migrationMessage;
  final bool usesCloud;

  static const empty = AppState(
    customers: [],
    trackedServices: [],
    inspections: [],
  );

  AppState copyWith({
    List<Customer>? customers,
    List<TrackedService>? trackedServices,
    List<ServiceInspection>? inspections,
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
      trackedServices: trackedServices ?? this.trackedServices,
      inspections: inspections ?? this.inspections,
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
  TrackedServicesRepository get _trackedRepo =>
      ref.read(trackedServicesRepositoryProvider);
  ServiceInspectionsRepository get _inspectionsRepo =>
      ref.read(serviceInspectionsRepositoryProvider);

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
        trackedServices: _local.loadTrackedServices(),
        inspections: _local.loadInspections(),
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
      trackedServices: [],
      inspections: [],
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
        trackedServicesRepository: _trackedRepo,
        inspectionsRepository: _inspectionsRepo,
        serviceTypesRepository: ref.read(serviceTypesRepositoryProvider),
      );
      final result = await migration.migrateIfNeeded(profile.companyId);
      if (generation != _loadGeneration) return;

      String? migrationMessage;
      if (result == LocalMigrationResult.migrated) {
        migrationMessage =
            'Datele locale au fost importate în contul firmei tale.';
      }

      final customers = await _customersRepo.list();
      final trackedServices = await _trackedRepo.list();
      final inspections = await _inspectionsRepo.list();
      if (generation != _loadGeneration) return;

      state = AppState(
        customers: customers,
        trackedServices: trackedServices,
        inspections: inspections,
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
        trackedServices: _local.loadTrackedServices(),
        inspections: _local.loadInspections(),
        usesCloud: false,
      );
      return;
    }
    final generation = ++_loadGeneration;
    state = state.copyWith(loading: true, clearError: true);
    await _bootstrapCloud(generation);
  }

  Future<void> _persistLocal(AppState next) {
    return _local.saveWorkflow(
      customers: next.customers,
      trackedServices: next.trackedServices,
      inspections: next.inspections,
    );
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

  // ---------------------------------------------------------------------------
  // Customers
  // ---------------------------------------------------------------------------

  Future<void> addCustomer(Customer customer) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final created = await _customersRepo.create(
          companyId: companyId,
          draft: customer,
        );
        state = state.copyWith(customers: [...state.customers, created]);
      } else {
        final next = state.copyWith(
          customers: [...state.customers, customer],
        );
        state = next;
        await _persistLocal(next);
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
        await _persistLocal(next);
      }
    });
  }

  Future<void> deleteCustomer(String customerId) async {
    await _runMutation(() async {
      if (_cloudMode) {
        await _customersRepo.delete(customerId);
      }
      final remainingServices = [
        for (final s in state.trackedServices)
          if (s.customerId != customerId) s,
      ];
      final remainingIds = {for (final s in remainingServices) s.id};
      final next = state.copyWith(
        customers: [
          for (final c in state.customers)
            if (c.id != customerId) c,
        ],
        trackedServices: remainingServices,
        inspections: [
          for (final i in state.inspections)
            if (remainingIds.contains(i.trackedServiceId)) i,
        ],
      );
      state = next;
      if (!_cloudMode) await _persistLocal(next);
    });
  }

  // ---------------------------------------------------------------------------
  // Tracked services
  // ---------------------------------------------------------------------------

  Future<TrackedService> createTrackedService({
    required TrackedService draft,
    required DateTime lastInspectionDate,
  }) async {
    late TrackedService createdService;
    await _runMutation(() async {
      final withLocation = await _ensureLocationId(draft);
      final customerId = withLocation.customerId?.trim();
      final hasCustomer = customerId != null && customerId.isNotEmpty;
      if (!hasCustomer &&
          (withLocation.locationId == null ||
              withLocation.locationId!.trim().isEmpty)) {
        throw StateError(
          'Serviciul propriu necesită o locație a firmei.',
        );
      }

      final firstDue = addCalendarMonths(
        dateOnly(lastInspectionDate),
        withLocation.recurrenceMonths,
      );

      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        createdService = await _trackedRepo.create(
          companyId: companyId,
          draft: withLocation,
        );
        final inspection = await _inspectionsRepo.create(
          companyId: companyId,
          draft: ServiceInspection(
            id: '',
            companyId: companyId,
            trackedServiceId: createdService.id,
            dueDate: firstDue,
            status: InspectionOperationalStatus.toContact,
            notes: withLocation.notes,
          ),
        );
        state = state.copyWith(
          trackedServices: [...state.trackedServices, createdService],
          inspections: [...state.inspections, inspection],
        );
      } else {
        createdService = withLocation;
        final inspection = ServiceInspection(
          id: 'insp-${withLocation.id}',
          trackedServiceId: withLocation.id,
          dueDate: firstDue,
          status: InspectionOperationalStatus.toContact,
          notes: withLocation.notes,
        );
        final next = state.copyWith(
          trackedServices: [...state.trackedServices, withLocation],
          inspections: [...state.inspections, inspection],
        );
        state = next;
        await _persistLocal(next);
      }
    });
    return createdService;
  }

  Future<TrackedService> _ensureLocationId(TrackedService draft) async {
    if (draft.locationId != null && draft.locationId!.trim().isNotEmpty) {
      return draft;
    }
    if (_cloudMode) {
      final companyId = await _requireCompanyId();
      final loc =
          await ref.read(locationsRepositoryProvider).ensureDefault(companyId);
      return draft.copyWith(locationId: loc.id, locationName: loc.name);
    }
    final locs = _local.loadLocations();
    final def = locs.firstWhere(
      (l) => l.isDefault,
      orElse: () => locs.first,
    );
    return draft.copyWith(locationId: def.id, locationName: def.name);
  }

  Future<void> updateTrackedService(TrackedService service) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final updated = await _trackedRepo.update(
          companyId: companyId,
          service: service,
        );
        state = state.copyWith(
          trackedServices: [
            for (final s in state.trackedServices)
              if (s.id == updated.id) updated else s,
          ],
        );
      } else {
        final next = state.copyWith(
          trackedServices: [
            for (final s in state.trackedServices)
              if (s.id == service.id) service else s,
          ],
        );
        state = next;
        await _persistLocal(next);
      }
    });
  }

  Future<void> deleteTrackedService(String serviceId) async {
    await _runMutation(() async {
      if (_cloudMode) {
        await _trackedRepo.delete(serviceId);
      }
      final next = state.copyWith(
        trackedServices: [
          for (final s in state.trackedServices)
            if (s.id != serviceId) s,
        ],
        inspections: [
          for (final i in state.inspections)
            if (i.trackedServiceId != serviceId) i,
        ],
      );
      state = next;
      if (!_cloudMode) await _persistLocal(next);
    });
  }

  // ---------------------------------------------------------------------------
  // Operational workflow
  // ---------------------------------------------------------------------------

  Future<void> markInspectionContacted({
    required String inspectionId,
    String contactNotes = '',
  }) async {
    await _runMutation(() async {
      final now = DateTime.now().toUtc();
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final updated = await _inspectionsRepo.markContacted(
          companyId: companyId,
          inspectionId: inspectionId,
          contactNotes: contactNotes,
          contactedAt: now,
        );
        state = state.copyWith(
          inspections: [
            for (final i in state.inspections)
              if (i.id == updated.id) updated else i,
          ],
        );
      } else {
        final next = state.copyWith(
          inspections: [
            for (final i in state.inspections)
              if (i.id == inspectionId)
                i.copyWith(
                  status: InspectionOperationalStatus.contacted,
                  contactedAt: now,
                  contactNotes: contactNotes,
                )
              else
                i,
          ],
        );
        state = next;
        await _persistLocal(next);
      }
    });
  }

  Future<void> scheduleInspection({
    required String inspectionId,
    required DateTime scheduledDate,
    String notes = '',
  }) async {
    await _runMutation(() async {
      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final updated = await _inspectionsRepo.schedule(
          companyId: companyId,
          inspectionId: inspectionId,
          scheduledDate: scheduledDate,
          notes: notes,
        );
        state = state.copyWith(
          inspections: [
            for (final i in state.inspections)
              if (i.id == updated.id) updated else i,
          ],
        );
      } else {
        final next = state.copyWith(
          inspections: [
            for (final i in state.inspections)
              if (i.id == inspectionId)
                i.copyWith(
                  status: InspectionOperationalStatus.scheduled,
                  scheduledDate: scheduledDate,
                  notes: notes.trim().isEmpty ? i.notes : notes.trim(),
                )
              else
                i,
          ],
        );
        state = next;
        await _persistLocal(next);
      }
    });
  }

  Future<void> completeInspection({
    required String inspectionId,
    required DateTime completedDate,
    String notes = '',
  }) async {
    await _runMutation(() async {
      final existing = state.inspections.firstWhere((i) => i.id == inspectionId);
      final service = state.trackedServices.firstWhere(
        (s) => s.id == existing.trackedServiceId,
      );
      final doneOn = dateOnly(completedDate);

      if (_cloudMode) {
        final companyId = await _requireCompanyId();
        final result = await _inspectionsRepo.complete(
          companyId: companyId,
          inspection: existing,
          service: service,
          completedDate: doneOn,
          notes: notes,
        );
        state = state.copyWith(
          inspections: [
            for (final i in state.inspections)
              if (i.id == result.completed.id) result.completed else i,
            result.next,
          ],
        );
      } else {
        final completed = existing.copyWith(
          status: InspectionOperationalStatus.completed,
          completedDate: doneOn,
          notes: notes.trim().isEmpty ? existing.notes : notes.trim(),
        );
        final nextInspection = ServiceInspection(
          id: 'insp-${service.id}-${doneOn.millisecondsSinceEpoch}',
          trackedServiceId: service.id,
          dueDate: addCalendarMonths(doneOn, service.recurrenceMonths),
          status: InspectionOperationalStatus.toContact,
        );
        final next = state.copyWith(
          inspections: [
            for (final i in state.inspections)
              if (i.id == completed.id) completed else i,
            nextInspection,
          ],
        );
        state = next;
        await _persistLocal(next);
      }
    });
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void clearMigrationMessage() {
    state = state.copyWith(clearMigrationMessage: true);
  }

  Customer? customerById(String id) {
    try {
      return state.customers.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  TrackedService? trackedServiceById(String id) {
    try {
      return state.trackedServices.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }
}

final appStateProvider =
    NotifierProvider<AppStateNotifier, AppState>(AppStateNotifier.new);

final customersProvider = Provider<List<Customer>>((ref) {
  return ref.watch(appStateProvider).customers;
});

final trackedServicesProvider = Provider<List<TrackedService>>((ref) {
  return ref.watch(appStateProvider).trackedServices;
});

final serviceInspectionsProvider = Provider<List<ServiceInspection>>((ref) {
  return ref.watch(appStateProvider).inspections;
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

final trackedServiceByIdProvider =
    Provider.family<TrackedService?, String>((ref, id) {
  try {
    return ref.watch(trackedServicesProvider).firstWhere((s) => s.id == id);
  } catch (_) {
    return null;
  }
});

final trackedServicesForCustomerProvider =
    Provider.family<List<TrackedService>, String>((ref, customerId) {
  return ref
      .watch(trackedServicesProvider)
      .where((s) => s.customerId == customerId && s.active)
      .toList(growable: false);
});

final trackedServicesForLocationProvider =
    Provider.family<List<TrackedService>, String>((ref, locationId) {
  return ref
      .watch(trackedServicesProvider)
      .where(
        (s) =>
            s.active &&
            s.locationId == locationId &&
            s.isOwnObligation,
      )
      .toList(growable: false);
});

final inspectionsForTrackedServiceProvider =
    Provider.family<List<ServiceInspection>, String>((ref, serviceId) {
  return historyForService(ref.watch(serviceInspectionsProvider), serviceId);
});

final trackedServiceOverviewsProvider = Provider<List<TrackedServiceOverview>>((
  ref,
) {
  final customers = ref.watch(customersProvider);
  final services = ref.watch(trackedServicesProvider);
  final inspections = ref.watch(serviceInspectionsProvider);
  final beneficiaryWorkspace =
      ref.watch(workspaceModeProvider) == WorkspaceMode.beneficiary;

  Customer? customerOf(String? id) {
    if (id == null || id.isEmpty) return null;
    try {
      return customers.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  return [
    for (final service in services)
      if (service.active &&
          (beneficiaryWorkspace
              ? service.isOwnObligation
              : !service.isOwnObligation))
        TrackedServiceOverview(
          service: service,
          currentInspection: currentOpenInspection(inspections, service.id),
          customer: customerOf(service.customerId),
        ),
  ];
});

final attentionOverviewsProvider = Provider<List<TrackedServiceOverview>>((
  ref,
) {
  final items = ref.watch(trackedServiceOverviewsProvider).where((o) {
    final days = o.daysRemaining;
    return days != null && days <= 30;
  }).toList()
    ..sort((a, b) {
      final ad = a.dueDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.dueDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return ad.compareTo(bd);
    });
  return items;
});
