import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/contracts/service_contract_rules.dart';
import '../data/service_contracts_repository.dart';
import '../models/service_contract.dart';
import 'auth_providers.dart';

final serviceContractsRepositoryProvider =
    Provider<ServiceContractsRepository>((ref) {
  return ServiceContractsRepository();
});

enum ContractListFilter { all, active, expiring, expired, draft, terminated }

class ServiceContractsState {
  const ServiceContractsState({
    this.items = const [],
    this.loading = false,
    this.saving = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
    this.filter = ContractListFilter.all,
  });

  final List<ServiceContract> items;
  final bool loading;
  final bool saving;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;
  final ContractListFilter filter;

  static const empty = ServiceContractsState();

  List<ServiceContract> filtered({DateTime? today}) {
    if (filter == ContractListFilter.all) return items;
    return items
        .where((c) {
          final life = c.lifecycle(today: today);
          switch (filter) {
            case ContractListFilter.all:
              return true;
            case ContractListFilter.active:
              return life == ContractLifecycle.active;
            case ContractListFilter.expiring:
              return life == ContractLifecycle.expiringSoon;
            case ContractListFilter.expired:
              return life == ContractLifecycle.expired ||
                  c.status == ServiceContractStatus.expired;
            case ContractListFilter.draft:
              return life == ContractLifecycle.draft;
            case ContractListFilter.terminated:
              return life == ContractLifecycle.terminated;
          }
        })
        .toList(growable: false);
  }

  ServiceContractsState copyWith({
    List<ServiceContract>? items,
    bool? loading,
    bool? saving,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    ContractListFilter? filter,
    bool clearError = false,
  }) {
    return ServiceContractsState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: unavailableReason ?? this.unavailableReason,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      filter: filter ?? this.filter,
    );
  }
}

final serviceContractsProvider =
    NotifierProvider<ServiceContractsNotifier, ServiceContractsState>(
  ServiceContractsNotifier.new,
);

class ServiceContractsNotifier extends Notifier<ServiceContractsState> {
  var _generation = 0;

  ServiceContractsRepository get _repo =>
      ref.read(serviceContractsRepositoryProvider);

  @override
  ServiceContractsState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);
    if (!cloud) {
      return const ServiceContractsState(
        cloudOnly: true,
        unavailableReason: 'Contractele sunt disponibile doar în modul cloud.',
      );
    }
    if (userId == null) return ServiceContractsState.empty;
    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const ServiceContractsState(loading: true);
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(generation);
  }

  void setFilter(ContractListFilter filter) {
    state = state.copyWith(filter: filter);
  }

  Future<void> _load(int generation) async {
    try {
      final items = await _repo.listMine();
      if (generation != _generation) return;
      state = state.copyWith(items: items, loading: false);
    } catch (e) {
      if (generation != _generation) return;
      state = ServiceContractsState(errorMessage: mapAuthErrorToMessage(e));
    }
  }

  void _replace(ServiceContract updated) {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == updated.id) updated else item,
      ],
      saving: false,
    );
  }

  Future<ServiceContract> create({
    required String providerCompanyId,
    required String title,
    required DateTime startDate,
    DateTime? endDate,
    String? locationId,
    String? beneficiaryServiceTypeId,
    String? trackedServiceId,
    String referenceCode = '',
    String renewalMode = 'none',
    int? renewalMonths,
    String notes = '',
    bool activate = false,
  }) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final created = await _repo.create(
        providerCompanyId: providerCompanyId,
        title: title,
        startDate: startDate,
        endDate: endDate,
        locationId: locationId,
        beneficiaryServiceTypeId: beneficiaryServiceTypeId,
        trackedServiceId: trackedServiceId,
        referenceCode: referenceCode,
        renewalMode: renewalMode,
        renewalMonths: renewalMonths,
        notes: notes,
        activate: activate,
      );
      state = state.copyWith(items: [created, ...state.items], saving: false);
      return created;
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> activate(ServiceContract contract) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      _replace(await _repo.activate(contract.id));
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> terminate(ServiceContract contract) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      _replace(await _repo.terminate(contract.id));
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> updateContract({
    required ServiceContract contract,
    String? title,
    String? referenceCode,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? renewalMode,
    int? renewalMonths,
    String? notes,
  }) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      _replace(
        await _repo.update(
          contractId: contract.id,
          title: title,
          referenceCode: referenceCode,
          startDate: startDate,
          endDate: endDate,
          clearEndDate: clearEndDate,
          renewalMode: renewalMode,
          renewalMonths: renewalMonths,
          notes: notes,
        ),
      );
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }
}

final contractForTrackedServiceProvider =
    Provider.family<ServiceContract?, String>((ref, trackedServiceId) {
  final items = ref.watch(serviceContractsProvider).items;
  return activeContractForTrackedService(
    items: items,
    trackedServiceId: trackedServiceId,
  );
});
