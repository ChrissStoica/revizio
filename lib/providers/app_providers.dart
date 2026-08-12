import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mock_data.dart';
import '../models/customer.dart';
import '../models/service_revision.dart';

class AppState {
  const AppState({
    required this.customers,
    required this.revisions,
  });

  final List<Customer> customers;
  final List<ServiceRevision> revisions;

  AppState copyWith({
    List<Customer>? customers,
    List<ServiceRevision>? revisions,
  }) {
    return AppState(
      customers: customers ?? this.customers,
      revisions: revisions ?? this.revisions,
    );
  }
}

class AppStateNotifier extends Notifier<AppState> {
  @override
  AppState build() {
    return AppState(
      customers: List<Customer>.from(MockData.customers),
      revisions: List<ServiceRevision>.from(MockData.revisions),
    );
  }

  void addCustomer(Customer customer) {
    state = state.copyWith(
      customers: [...state.customers, customer],
    );
  }

  void addRevision(ServiceRevision revision) {
    state = state.copyWith(
      revisions: [...state.revisions, revision],
    );
  }

  void markRevisionContacted(String revisionId) {
    state = state.copyWith(
      revisions: [
        for (final r in state.revisions)
          if (r.id == revisionId) r.copyWith(contacted: true) else r,
      ],
    );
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
