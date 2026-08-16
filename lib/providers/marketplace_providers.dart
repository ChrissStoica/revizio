import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../data/marketplace_repository.dart';
import '../models/marketplace_provider.dart';
import 'auth_providers.dart';

final marketplaceRepositoryProvider = Provider<MarketplaceRepository>((ref) {
  return MarketplaceRepository();
});

class MarketplaceSearchState {
  const MarketplaceSearchState({
    this.serviceQuery = '',
    this.city = '',
    this.providerName = '',
    this.results = const [],
    this.loading = false,
    this.searched = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
    this.entry,
  });

  final String serviceQuery;
  final String city;
  final String providerName;
  final List<MarketplaceSearchHit> results;
  final bool loading;
  final bool searched;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;
  final MarketplaceEntryContext? entry;

  static const empty = MarketplaceSearchState();

  MarketplaceSearchState copyWith({
    String? serviceQuery,
    String? city,
    String? providerName,
    List<MarketplaceSearchHit>? results,
    bool? loading,
    bool? searched,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    MarketplaceEntryContext? entry,
    bool clearError = false,
    bool clearEntry = false,
  }) {
    return MarketplaceSearchState(
      serviceQuery: serviceQuery ?? this.serviceQuery,
      city: city ?? this.city,
      providerName: providerName ?? this.providerName,
      results: results ?? this.results,
      loading: loading ?? this.loading,
      searched: searched ?? this.searched,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: unavailableReason ?? this.unavailableReason,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      entry: clearEntry ? null : (entry ?? this.entry),
    );
  }
}

final marketplaceSearchProvider =
    NotifierProvider<MarketplaceSearchNotifier, MarketplaceSearchState>(
  MarketplaceSearchNotifier.new,
);

class MarketplaceSearchNotifier extends Notifier<MarketplaceSearchState> {
  MarketplaceRepository get _repo => ref.read(marketplaceRepositoryProvider);

  @override
  MarketplaceSearchState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    if (!cloud) {
      return const MarketplaceSearchState(
        cloudOnly: true,
        unavailableReason:
            'Marketplace-ul este disponibil doar în modul cloud.',
      );
    }
    return MarketplaceSearchState.empty;
  }

  void setEntry(MarketplaceEntryContext entry) {
    state = state.copyWith(
      entry: entry,
      serviceQuery: entry.serviceNeedQuery,
      city: entry.locationCity,
      clearError: true,
    );
  }

  void updateFilters({
    String? serviceQuery,
    String? city,
    String? providerName,
  }) {
    state = state.copyWith(
      serviceQuery: serviceQuery ?? state.serviceQuery,
      city: city ?? state.city,
      providerName: providerName ?? state.providerName,
    );
  }

  Future<void> search() async {
    if (state.cloudOnly) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final rows = await _repo.search(
        serviceQuery: state.serviceQuery,
        city: state.city,
        providerName: state.providerName,
      );
      state = state.copyWith(
        results: rows,
        loading: false,
        searched: true,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        searched: true,
        errorMessage: mapAuthErrorToMessage(e),
      );
    }
  }
}

final marketplaceProviderDetailProvider = FutureProvider.autoDispose
    .family<MarketplaceProviderDetail, String>((ref, companyId) async {
  final cloud = ref.watch(supabaseConfiguredProvider);
  if (!cloud) {
    throw StateError('Marketplace-ul este disponibil doar în modul cloud.');
  }
  return ref.read(marketplaceRepositoryProvider).getDetail(companyId);
});
