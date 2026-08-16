import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../data/preferred_providers_repository.dart';
import '../models/preferred_provider.dart';
import 'auth_providers.dart';

final preferredProvidersRepositoryProvider =
    Provider<PreferredProvidersRepository>((ref) {
  return PreferredProvidersRepository();
});

class PreferredProvidersState {
  const PreferredProvidersState({
    this.items = const [],
    this.loading = false,
    this.saving = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
  });

  final List<PreferredProvider> items;
  final bool loading;
  final bool saving;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;

  static const empty = PreferredProvidersState();

  PreferredProvidersState copyWith({
    List<PreferredProvider>? items,
    bool? loading,
    bool? saving,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PreferredProvidersState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: unavailableReason ?? this.unavailableReason,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final preferredProvidersProvider =
    NotifierProvider<PreferredProvidersNotifier, PreferredProvidersState>(
  PreferredProvidersNotifier.new,
);

class PreferredProvidersNotifier extends Notifier<PreferredProvidersState> {
  var _generation = 0;

  PreferredProvidersRepository get _repo =>
      ref.read(preferredProvidersRepositoryProvider);

  @override
  PreferredProvidersState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);

    if (!cloud) {
      return const PreferredProvidersState(
        cloudOnly: true,
        unavailableReason:
            'Prestatorii preferați sunt disponibili doar în modul cloud.',
      );
    }
    if (userId == null) return PreferredProvidersState.empty;

    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const PreferredProvidersState(loading: true);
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
        state = const PreferredProvidersState(
          unavailableReason: 'Firma nu a fost găsită.',
        );
        return;
      }
      if (!company.isBeneficiary) {
        state = const PreferredProvidersState(
          unavailableReason:
              'Prestatorii preferați sunt pentru firme beneficiare.',
        );
        return;
      }

      var items = await _repo.listForBeneficiary(company.id);
      final summaries = await _repo.fetchProviderSummaries(
        items.map((e) => e.providerCompanyId),
      );
      items = [
        for (final item in items)
          item.copyWith(
            providerDisplayName:
                summaries[item.providerCompanyId]?.displayName ??
                    item.providerDisplayName,
            providerCity:
                summaries[item.providerCompanyId]?.city ?? item.providerCity,
          ),
      ];

      if (generation != _generation) return;
      state = PreferredProvidersState(items: items);
    } catch (e) {
      if (generation != _generation) return;
      state = PreferredProvidersState(
        errorMessage: mapAuthErrorToMessage(e),
      );
    }
  }

  PreferredProvider? resolve({
    required String? serviceTypeId,
    String? locationId,
  }) {
    if (serviceTypeId == null || serviceTypeId.isEmpty) return null;
    return resolvePreferredProvider(
      items: state.items,
      beneficiaryServiceTypeId: serviceTypeId,
      locationId: locationId,
    );
  }

  Future<List<ProviderLinkCandidate>> search(String query) {
    return _repo.searchProviders(query);
  }

  Future<void> setPreferred({
    required String providerCompanyId,
    required String beneficiaryServiceTypeId,
    String? locationId,
    String? providerDisplayName,
  }) async {
    final company = await ref.read(currentCompanyProvider.future);
    if (company == null) throw StateError('Firma lipsește.');
    if (!company.isBeneficiary) {
      throw StateError('Doar firmele beneficiare pot seta prestatorul preferat.');
    }
    if (company.id == providerCompanyId) {
      throw StateError('Nu poți seta propria firmă ca prestator preferat.');
    }

    state = state.copyWith(saving: true, clearError: true);
    try {
      final saved = await _repo.upsert(
        beneficiaryCompanyId: company.id,
        providerCompanyId: providerCompanyId,
        beneficiaryServiceTypeId: beneficiaryServiceTypeId,
        locationId: locationId,
      );
      final enriched = saved.copyWith(
        providerDisplayName: providerDisplayName ?? saved.providerDisplayName,
      );

      final next = [
        for (final item in state.items)
          if (!(item.beneficiaryServiceTypeId == beneficiaryServiceTypeId &&
              ((locationId == null || locationId.isEmpty)
                  ? (item.locationId == null || item.locationId!.isEmpty)
                  : item.locationId == locationId)))
            item,
        enriched,
      ];
      state = state.copyWith(items: next, saving: false);
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> removePreferred(PreferredProvider preferred) async {
    final company = await ref.read(currentCompanyProvider.future);
    if (company == null) return;
    state = state.copyWith(saving: true, clearError: true);
    try {
      await _repo.remove(
        beneficiaryCompanyId: company.id,
        preferredId: preferred.id,
      );
      state = state.copyWith(
        items: state.items.where((e) => e.id != preferred.id).toList(),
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
