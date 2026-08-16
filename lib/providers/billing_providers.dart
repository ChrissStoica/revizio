import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/billing/company_entitlements.dart';
import '../data/billing_repository.dart';
import '../models/billing.dart';
import 'auth_providers.dart';

final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return BillingRepository();
});

class BillingState {
  const BillingState({
    this.plans = const [],
    this.subscription,
    this.usage = const CompanyUsageCounts(),
    this.loading = false,
    this.cloudOnly = false,
    this.unavailableReason,
    this.errorMessage,
  });

  final List<BillingPlan> plans;
  final CompanySubscription? subscription;
  final CompanyUsageCounts usage;
  final bool loading;
  final bool cloudOnly;
  final String? unavailableReason;
  final String? errorMessage;

  CompanyEntitlements get entitlements {
    if (cloudOnly) return CompanyEntitlements.localDemo;
    return subscription?.entitlements ?? CompanyEntitlements.fullAccess;
  }

  static const empty = BillingState();

  BillingState copyWith({
    List<BillingPlan>? plans,
    CompanySubscription? subscription,
    CompanyUsageCounts? usage,
    bool? loading,
    bool? cloudOnly,
    String? unavailableReason,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BillingState(
      plans: plans ?? this.plans,
      subscription: subscription ?? this.subscription,
      usage: usage ?? this.usage,
      loading: loading ?? this.loading,
      cloudOnly: cloudOnly ?? this.cloudOnly,
      unavailableReason: unavailableReason ?? this.unavailableReason,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final billingProvider = NotifierProvider<BillingNotifier, BillingState>(
  BillingNotifier.new,
);

class BillingNotifier extends Notifier<BillingState> {
  var _generation = 0;

  BillingRepository get _repo => ref.read(billingRepositoryProvider);

  @override
  BillingState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);
    if (!cloud) {
      return const BillingState(
        cloudOnly: true,
        unavailableReason: 'Facturarea cloud este disponibilă doar cu Supabase.',
      );
    }
    if (userId == null) return BillingState.empty;
    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const BillingState(loading: true);
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(generation);
  }

  Future<void> _load(int generation) async {
    try {
      final plans = await _repo.listPublicPlans();
      final sub = await _repo.ensureMySubscription();
      final usage = await _repo.usageCounts();
      if (generation != _generation) return;
      state = BillingState(
        plans: plans,
        subscription: sub,
        usage: usage,
      );
    } catch (e) {
      if (generation != _generation) return;
      // Fail open for core product if billing tables not migrated yet.
      state = BillingState(
        errorMessage: mapAuthErrorToMessage(e),
        subscription: null,
      );
    }
  }
}

final companyEntitlementsProvider = Provider<CompanyEntitlements>((ref) {
  final cloud = ref.watch(supabaseConfiguredProvider);
  if (!cloud) return CompanyEntitlements.localDemo;
  final billing = ref.watch(billingProvider);
  if (billing.loading && billing.subscription == null) {
    // During load, do not lock V2 features for grandfathered majority.
    return CompanyEntitlements.fullAccess;
  }
  if (billing.errorMessage != null && billing.subscription == null) {
    return CompanyEntitlements.fullAccess;
  }
  return billing.entitlements;
});
