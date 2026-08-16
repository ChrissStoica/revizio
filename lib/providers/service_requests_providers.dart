import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/service_requests/service_request_status.dart';
import '../data/service_requests_repository.dart';
import '../models/service_request.dart';
import 'app_providers.dart';
import 'auth_providers.dart';

final serviceRequestsRepositoryProvider =
    Provider<ServiceRequestsRepository>((ref) {
  return ServiceRequestsRepository();
});

class ServiceRequestsState {
  const ServiceRequestsState({
    this.items = const [],
    this.loading = false,
    this.saving = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
  });

  final List<ServiceRequest> items;
  final bool loading;
  final bool saving;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;

  static const empty = ServiceRequestsState();

  List<ServiceRequest> forProviderInbox(String providerCompanyId) => items
      .where((e) => e.providerCompanyId == providerCompanyId)
      .toList(growable: false);

  List<ServiceRequest> forBeneficiary(String beneficiaryCompanyId) => items
      .where((e) => e.beneficiaryCompanyId == beneficiaryCompanyId)
      .toList(growable: false);

  ServiceRequestsState copyWith({
    List<ServiceRequest>? items,
    bool? loading,
    bool? saving,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ServiceRequestsState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: unavailableReason ?? this.unavailableReason,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final serviceRequestsProvider =
    NotifierProvider<ServiceRequestsNotifier, ServiceRequestsState>(
  ServiceRequestsNotifier.new,
);

class ServiceRequestsNotifier extends Notifier<ServiceRequestsState> {
  var _generation = 0;

  ServiceRequestsRepository get _repo =>
      ref.read(serviceRequestsRepositoryProvider);

  @override
  ServiceRequestsState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);
    if (!cloud) {
      return const ServiceRequestsState(
        cloudOnly: true,
        unavailableReason:
            'Cererile de serviciu sunt disponibile doar în modul cloud.',
      );
    }
    if (userId == null) return ServiceRequestsState.empty;

    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const ServiceRequestsState(loading: true);
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(generation);
  }

  Future<void> _load(int generation) async {
    try {
      final items = await _repo.listMine();
      if (generation != _generation) return;
      state = ServiceRequestsState(items: items);
    } catch (e) {
      if (generation != _generation) return;
      state = ServiceRequestsState(errorMessage: mapAuthErrorToMessage(e));
    }
  }

  void _replace(ServiceRequest updated) {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == updated.id) updated else item,
      ],
      saving: false,
    );
  }

  Future<ServiceRequest> createRequest({
    required String trackedServiceId,
    required String serviceInspectionId,
    required String providerCompanyId,
    required DateTime requestedAt,
    String beneficiaryMessage = '',
    String? locationId,
    String? beneficiaryServiceTypeId,
  }) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final created = await _repo.create(
        trackedServiceId: trackedServiceId,
        serviceInspectionId: serviceInspectionId,
        providerCompanyId: providerCompanyId,
        requestedAt: requestedAt,
        beneficiaryMessage: beneficiaryMessage,
        locationId: locationId,
        beneficiaryServiceTypeId: beneficiaryServiceTypeId,
      );
      state = state.copyWith(
        items: [created, ...state.items],
        saving: false,
      );
      return created;
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> accept(ServiceRequest request, {String message = ''}) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated = await _repo.accept(
        requestId: request.id,
        providerMessage: message,
      );
      _replace(updated);
      // Refresh inspections so scheduled status appears in UI.
      await ref.read(appStateProvider.notifier).refresh();
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> reject(ServiceRequest request, {String message = ''}) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated = await _repo.reject(
        requestId: request.id,
        providerMessage: message,
      );
      _replace(updated);
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> proposeDate(
    ServiceRequest request, {
    required DateTime proposedAt,
    String message = '',
  }) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated = await _repo.proposeDate(
        requestId: request.id,
        proposedAt: proposedAt,
        providerMessage: message,
      );
      _replace(updated);
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> cancel(ServiceRequest request) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated = await _repo.cancel(requestId: request.id);
      _replace(updated);
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  void clearError() => state = state.copyWith(clearError: true);
}

/// Convenience: active request for inspection+provider from loaded state.
final activeServiceRequestProvider =
    Provider.family<ServiceRequest?, ({String inspectionId, String providerId})>(
  (ref, key) {
    final items = ref.watch(serviceRequestsProvider).items;
    return activeRequestFor(
      items: items,
      inspectionId: key.inspectionId,
      providerCompanyId: key.providerId,
    );
  },
);

final providerInboxRequestsProvider = Provider<List<ServiceRequest>>((ref) {
  final company = ref.watch(currentCompanyProvider).value;
  final items = ref.watch(serviceRequestsProvider).items;
  if (company == null || !company.isProvider) return const [];
  return items
      .where((e) => e.providerCompanyId == company.id)
      .where(
        (e) =>
            e.status == ServiceRequestStatus.sent ||
            e.status == ServiceRequestStatus.rescheduleProposed ||
            e.status == ServiceRequestStatus.accepted,
      )
      .toList(growable: false);
});
