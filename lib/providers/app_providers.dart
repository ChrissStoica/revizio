import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store.dart';
import '../models/customer.dart';
import '../models/service_revision.dart';

/// Must be overridden in [main] (and tests) with a ready [LocalStore].
final localStoreProvider = Provider<LocalStore>((ref) {
  throw StateError(
    'localStoreProvider must be overridden with LocalStore.create()',
  );
});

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
  LocalStore get _store => ref.read(localStoreProvider);

  @override
  AppState build() {
    return AppState(
      customers: _store.loadCustomers(),
      revisions: _store.loadRevisions(),
    );
  }

  void addCustomer(Customer customer) {
    final next = state.copyWith(
      customers: [...state.customers, customer],
    );
    state = next;
    _persist(next);
  }

  void updateCustomer(Customer customer) {
    final next = state.copyWith(
      customers: [
        for (final c in state.customers)
          if (c.id == customer.id) customer else c,
      ],
    );
    state = next;
    _persist(next);
  }

  void deleteCustomer(String customerId) {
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
    _persist(next);
  }

  void addRevision(ServiceRevision revision) {
    final next = state.copyWith(
      revisions: [...state.revisions, revision],
    );
    state = next;
    _persist(next);
  }

  void updateRevision(ServiceRevision revision) {
    final next = state.copyWith(
      revisions: [
        for (final r in state.revisions)
          if (r.id == revision.id) revision else r,
      ],
    );
    state = next;
    _persist(next);
  }

  void deleteRevision(String revisionId) {
    final next = state.copyWith(
      revisions: [
        for (final r in state.revisions)
          if (r.id != revisionId) r,
      ],
    );
    state = next;
    _persist(next);
  }

  void markRevisionContacted(String revisionId) {
    final next = state.copyWith(
      revisions: [
        for (final r in state.revisions)
          if (r.id == revisionId) r.copyWith(contacted: true) else r,
      ],
    );
    state = next;
    _persist(next);
  }

  void _persist(AppState next) {
    unawaited(
      _store.saveAll(
        customers: next.customers,
        revisions: next.revisions,
      ),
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
