import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../data/service_types_repository.dart';
import '../models/service_type.dart';
import 'app_providers.dart';
import 'auth_providers.dart';

class ServiceTypesState {
  const ServiceTypesState({
    this.items = const [],
    this.loading = false,
    this.saving = false,
    this.errorMessage,
  });

  final List<ServiceType> items;
  final bool loading;
  final bool saving;
  final String? errorMessage;

  static const empty = ServiceTypesState();

  List<ServiceType> get activeItems =>
      items.where((t) => t.active).toList(growable: false);

  ServiceTypesState copyWith({
    List<ServiceType>? items,
    bool? loading,
    bool? saving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ServiceTypesState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ServiceTypesNotifier extends Notifier<ServiceTypesState> {
  var _generation = 0;

  ServiceTypesRepository get _repo => ref.read(serviceTypesRepositoryProvider);

  @override
  ServiceTypesState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);

    if (!cloud || userId == null) {
      return ServiceTypesState.empty;
    }

    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const ServiceTypesState(loading: true);
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    await _load(generation);
  }

  Future<void> _load(int generation) async {
    try {
      final profile = await ref.read(authRepositoryProvider).fetchMyProfile();
      if (profile == null) {
        if (generation != _generation) return;
        state = state.copyWith(
          loading: false,
          errorMessage: 'Profilul firmei nu a fost găsit.',
        );
        return;
      }

      await _repo.ensureDefaultsIfEmpty(profile.companyId);
      final items = await _repo.listForCompany(profile.companyId);
      if (generation != _generation) return;
      state = ServiceTypesState(items: items);
    } catch (e) {
      if (generation != _generation) return;
      state = state.copyWith(
        loading: false,
        errorMessage: mapAppErrorToMessage(e),
      );
    }
  }

  Future<String> _companyId() async {
    final profile = await ref.read(authRepositoryProvider).fetchMyProfile();
    final id = profile?.companyId;
    if (id == null || id.isEmpty) {
      throw StateError('Missing company profile');
    }
    return id;
  }

  Future<void> add({
    required String name,
    required int defaultRecurrenceMonths,
    required int defaultNotificationDays,
    bool active = true,
  }) async {
    await _mutate(() async {
      final companyId = await _companyId();
      final created = await _repo.create(
        companyId: companyId,
        name: name,
        defaultRecurrenceMonths: defaultRecurrenceMonths,
        defaultNotificationDays: defaultNotificationDays,
        active: active,
      );
      state = state.copyWith(
        items: [...state.items, created]
          ..sort((a, b) => a.name.compareTo(b.name)),
      );
    });
  }

  Future<void> updateType(ServiceType type) async {
    await _mutate(() async {
      final updated = await _repo.update(type);
      state = state.copyWith(
        items: [
          for (final t in state.items)
            if (t.id == updated.id) updated else t,
        ]..sort((a, b) => a.name.compareTo(b.name)),
      );
    });
  }

  Future<void> setActive(String id, bool active) async {
    await _mutate(() async {
      final updated = await _repo.setActive(id: id, active: active);
      state = state.copyWith(
        items: [
          for (final t in state.items)
            if (t.id == updated.id) updated else t,
        ],
      );
    });
  }

  Future<void> deleteType(ServiceType type) async {
    await _mutate(() async {
      try {
        await _repo.deleteIfUnused(type);
      } on ServiceTypeInUseException catch (e) {
        throw StateError(
          'Tipul „${e.name}” este folosit de ${e.usageCount} revizii. '
          'Dezactivează-l în loc să îl ștergi.',
        );
      }
      state = state.copyWith(
        items: [
          for (final t in state.items)
            if (t.id != type.id) t,
        ],
      );
    });
  }

  Future<void> _mutate(Future<void> Function() action) async {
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

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final serviceTypesProvider =
    NotifierProvider<ServiceTypesNotifier, ServiceTypesState>(
  ServiceTypesNotifier.new,
);

final activeServiceTypesProvider = Provider<List<ServiceType>>((ref) {
  return ref.watch(serviceTypesProvider).activeItems;
});

final allServiceTypesProvider = Provider<List<ServiceType>>((ref) {
  return ref.watch(serviceTypesProvider).items;
});
