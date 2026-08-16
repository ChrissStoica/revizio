import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/provider_identity/provider_publish_readiness.dart';
import '../data/provider_identity_repository.dart';
import '../models/provider_coverage_area.dart';
import '../models/provider_profile.dart';
import '../models/provider_service_offering.dart';
import 'auth_providers.dart';

final providerIdentityRepositoryProvider =
    Provider<ProviderIdentityRepository>((ref) {
  return ProviderIdentityRepository();
});

class ProviderIdentityState {
  const ProviderIdentityState({
    this.profile,
    this.services = const [],
    this.coverage = const [],
    this.loading = false,
    this.saving = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
  });

  final ProviderProfile? profile;
  final List<ProviderServiceOffering> services;
  final List<ProviderCoverageArea> coverage;
  final bool loading;
  final bool saving;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;

  static const empty = ProviderIdentityState();

  int get activeServiceCount => services.where((s) => s.active).length;

  ProviderIdentityState copyWith({
    ProviderProfile? profile,
    List<ProviderServiceOffering>? services,
    List<ProviderCoverageArea>? coverage,
    bool? loading,
    bool? saving,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    bool clearError = false,
    bool clearUnavailable = false,
  }) {
    return ProviderIdentityState(
      profile: profile ?? this.profile,
      services: services ?? this.services,
      coverage: coverage ?? this.coverage,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: clearUnavailable
          ? null
          : (unavailableReason ?? this.unavailableReason),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final providerIdentityProvider =
    NotifierProvider<ProviderIdentityNotifier, ProviderIdentityState>(
  ProviderIdentityNotifier.new,
);

class ProviderIdentityNotifier extends Notifier<ProviderIdentityState> {
  var _generation = 0;

  ProviderIdentityRepository get _repo =>
      ref.read(providerIdentityRepositoryProvider);

  @override
  ProviderIdentityState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);

    if (!cloud) {
      return const ProviderIdentityState(
        cloudOnly: true,
        unavailableReason:
            'Profilul de prestator este disponibil doar în modul cloud (Supabase).',
      );
    }
    if (userId == null) {
      return ProviderIdentityState.empty;
    }

    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const ProviderIdentityState(loading: true);
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(generation);
  }

  Future<void> _load(int generation) async {
    try {
      final company = await ref.read(currentCompanyProvider.future);
      if (generation != _generation) return;

      if (company == null) {
        state = const ProviderIdentityState(
          unavailableReason: 'Firma nu a fost găsită.',
        );
        return;
      }
      if (!company.isProvider) {
        state = const ProviderIdentityState(
          unavailableReason:
              'Profilul de prestator este disponibil doar pentru firme '
              'cu capacitatea Prestator activă.',
        );
        return;
      }

      final profile = await _repo.ensureMine();
      final services = await _repo.listServices(company.id);
      final coverage = await _repo.listCoverage(company.id);
      if (generation != _generation) return;
      state = ProviderIdentityState(
        profile: profile,
        services: services,
        coverage: coverage,
      );
    } catch (e) {
      if (generation != _generation) return;
      state = ProviderIdentityState(
        errorMessage: mapAuthErrorToMessage(e),
      );
    }
  }

  ProviderPublishReadiness readinessFor(ProviderProfile profile) {
    final company = ref.read(currentCompanyProvider).value;
    return evaluateProviderPublishReadiness(
      companyIsProvider: company?.isProvider ?? false,
      companyName: company?.name ?? '',
      displayName: profile.displayName,
      activeOfferedServices: state.activeServiceCount,
    );
  }

  Future<void> saveProfile(ProviderProfile profile) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      if (profile.isPublished) {
        final readiness = readinessFor(profile);
        if (!readiness.canPublish) {
          throw StateError(readiness.reasons.join(' '));
        }
      }
      final updated = await _repo.updateProfile(profile);
      state = state.copyWith(profile: updated, saving: false);
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> addService({
    required String title,
    String? serviceTypeId,
    String description = '',
    bool active = true,
    required ProviderPricingMode pricingMode,
    double? priceAmount,
    String currency = 'RON',
  }) async {
    final profile = state.profile;
    final company = await ref.read(currentCompanyProvider.future);
    if (profile == null || company == null) {
      throw StateError('Profilul prestatorului lipsește.');
    }
    if (!pricingMode.isValidPrice(priceAmount)) {
      throw StateError('Prețul este obligatoriu pentru acest mod de tarifare.');
    }
    state = state.copyWith(saving: true, clearError: true);
    try {
      final created = await _repo.createService(
        companyId: company.id,
        providerProfileId: profile.id,
        title: title,
        serviceTypeId: serviceTypeId,
        description: description,
        active: active,
        pricingMode: pricingMode.dbValue,
        priceAmount: priceAmount,
        currency: currency,
      );
      state = state.copyWith(
        services: [...state.services, created]
          ..sort((a, b) => a.title.compareTo(b.title)),
        saving: false,
      );
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> updateService(ProviderServiceOffering service) async {
    if (!service.pricingMode.isValidPrice(service.priceAmount)) {
      throw StateError('Prețul este obligatoriu pentru acest mod de tarifare.');
    }
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated = await _repo.updateService(service);
      state = state.copyWith(
        services: [
          for (final s in state.services)
            if (s.id == updated.id) updated else s,
        ]..sort((a, b) => a.title.compareTo(b.title)),
        saving: false,
      );
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> deleteService(ProviderServiceOffering service) async {
    final company = await ref.read(currentCompanyProvider.future);
    if (company == null) return;
    state = state.copyWith(saving: true, clearError: true);
    try {
      await _repo.deleteService(companyId: company.id, serviceId: service.id);
      final next = state.services.where((s) => s.id != service.id).toList();
      var profile = state.profile;
      if (profile != null &&
          profile.isPublished &&
          next.where((s) => s.active).isEmpty) {
        profile =
            await _repo.updateProfile(profile.copyWith(isPublished: false));
      }
      state = state.copyWith(
        services: next,
        profile: profile,
        saving: false,
      );
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> addCoverage({
    String city = '',
    String county = '',
    String notes = '',
  }) async {
    final profile = state.profile;
    final company = await ref.read(currentCompanyProvider.future);
    if (profile == null || company == null) {
      throw StateError('Profilul prestatorului lipsește.');
    }
    if (city.trim().isEmpty && county.trim().isEmpty) {
      throw StateError('Completează orașul sau județul.');
    }
    state = state.copyWith(saving: true, clearError: true);
    try {
      final created = await _repo.createCoverage(
        companyId: company.id,
        providerProfileId: profile.id,
        city: city,
        county: county,
        notes: notes,
      );
      state = state.copyWith(
        coverage: [...state.coverage, created],
        saving: false,
      );
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> deleteCoverage(ProviderCoverageArea area) async {
    final company = await ref.read(currentCompanyProvider.future);
    if (company == null) return;
    state = state.copyWith(saving: true, clearError: true);
    try {
      await _repo.deleteCoverage(companyId: company.id, coverageId: area.id);
      state = state.copyWith(
        coverage: state.coverage.where((c) => c.id != area.id).toList(),
        saving: false,
      );
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
