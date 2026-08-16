import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../data/provider_trust_repository.dart';
import '../models/provider_review.dart';
import 'auth_providers.dart';

final providerTrustRepositoryProvider = Provider<ProviderTrustRepository>((ref) {
  return ProviderTrustRepository();
});

class ProviderTrustState {
  const ProviderTrustState({
    this.reviews = const [],
    this.certifications = const [],
    this.myAggregate,
    this.loading = false,
    this.saving = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
  });

  final List<ProviderReview> reviews;
  final List<ProviderCertification> certifications;
  final ProviderTrustAggregate? myAggregate;
  final bool loading;
  final bool saving;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;

  static const empty = ProviderTrustState();

  ProviderTrustState copyWith({
    List<ProviderReview>? reviews,
    List<ProviderCertification>? certifications,
    ProviderTrustAggregate? myAggregate,
    bool? loading,
    bool? saving,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProviderTrustState(
      reviews: reviews ?? this.reviews,
      certifications: certifications ?? this.certifications,
      myAggregate: myAggregate ?? this.myAggregate,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: unavailableReason ?? this.unavailableReason,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final providerTrustProvider =
    NotifierProvider<ProviderTrustNotifier, ProviderTrustState>(
  ProviderTrustNotifier.new,
);

class ProviderTrustNotifier extends Notifier<ProviderTrustState> {
  var _generation = 0;

  ProviderTrustRepository get _repo =>
      ref.read(providerTrustRepositoryProvider);

  @override
  ProviderTrustState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);
    if (!cloud) {
      return const ProviderTrustState(
        cloudOnly: true,
        unavailableReason: 'Evaluările sunt disponibile doar în modul cloud.',
      );
    }
    if (userId == null) return ProviderTrustState.empty;

    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const ProviderTrustState(loading: true);
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(generation);
  }

  Future<void> _load(int generation) async {
    try {
      final company = await ref.read(currentCompanyProvider.future);
      final reviews = await _repo.listMine();
      List<ProviderCertification> certs = const [];
      ProviderTrustAggregate? agg;
      if (company != null && company.isProvider) {
        certs = await _repo.listCertifications(company.id);
        agg = await _repo.aggregate(company.id);
      }
      if (generation != _generation) return;
      state = ProviderTrustState(
        reviews: reviews,
        certifications: certs,
        myAggregate: agg,
      );
    } catch (e) {
      if (generation != _generation) return;
      state = ProviderTrustState(errorMessage: mapAuthErrorToMessage(e));
    }
  }

  Future<ProviderReview> createReview({
    required String serviceRequestId,
    required int overallRating,
    String commentText = '',
  }) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final created = await _repo.create(
        serviceRequestId: serviceRequestId,
        overallRating: overallRating,
        commentText: commentText,
      );
      state = state.copyWith(
        reviews: [created, ...state.reviews],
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

  Future<ProviderReview> updateReview({
    required String reviewId,
    required int overallRating,
    String commentText = '',
  }) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated = await _repo.update(
        reviewId: reviewId,
        overallRating: overallRating,
        commentText: commentText,
      );
      state = state.copyWith(
        reviews: [
          for (final r in state.reviews)
            if (r.id == updated.id) updated else r,
        ],
        saving: false,
      );
      return updated;
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: mapAuthErrorToMessage(e),
      );
      rethrow;
    }
  }

  Future<void> addCertification({
    required String title,
    String issuer = '',
    String identifier = '',
  }) async {
    final company = await ref.read(currentCompanyProvider.future);
    if (company == null) return;
    state = state.copyWith(saving: true, clearError: true);
    try {
      final created = await _repo.addCertification(
        providerCompanyId: company.id,
        title: title,
        issuer: issuer,
        identifier: identifier,
      );
      state = state.copyWith(
        certifications: [created, ...state.certifications],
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

  Future<void> removeCertification(ProviderCertification cert) async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      await _repo.deleteCertification(
        id: cert.id,
        providerCompanyId: cert.providerCompanyId,
      );
      state = state.copyWith(
        certifications: [
          for (final c in state.certifications)
            if (c.id != cert.id) c,
        ],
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
}

final providerTrustAggregateProvider =
    FutureProvider.autoDispose.family<ProviderTrustAggregate, String>(
  (ref, providerCompanyId) async {
    final cloud = ref.watch(supabaseConfiguredProvider);
    if (!cloud) return ProviderTrustAggregate.empty(providerCompanyId);
    return ref
        .read(providerTrustRepositoryProvider)
        .aggregate(providerCompanyId);
  },
);

final providerPublicReviewsProvider =
    FutureProvider.autoDispose.family<List<ProviderPublicReview>, String>(
  (ref, providerCompanyId) async {
    final cloud = ref.watch(supabaseConfiguredProvider);
    if (!cloud) return const [];
    return ref
        .read(providerTrustRepositoryProvider)
        .listPublic(providerCompanyId);
  },
);
