import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_error_mapper.dart';
import '../data/locations_repository.dart';
import '../models/location.dart';
import 'app_providers.dart';
import 'auth_providers.dart';

class LocationsState {
  const LocationsState({
    this.items = const [],
    this.loading = false,
    this.saving = false,
    this.errorMessage,
  });

  final List<CompanyLocation> items;
  final bool loading;
  final bool saving;
  final String? errorMessage;

  static const empty = LocationsState();

  CompanyLocation? get defaultLocation {
    for (final loc in items) {
      if (loc.isDefault) return loc;
    }
    return items.isEmpty ? null : items.first;
  }

  LocationsState copyWith({
    List<CompanyLocation>? items,
    bool? loading,
    bool? saving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LocationsState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class LocationsNotifier extends Notifier<LocationsState> {
  var _generation = 0;

  LocationsRepository get _repo => ref.read(locationsRepositoryProvider);

  @override
  LocationsState build() {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final userId = ref.watch(authUserIdProvider);

    if (!cloud) {
      final local = ref.watch(localStoreProvider);
      return LocationsState(items: local.loadLocations());
    }

    if (userId == null) {
      return LocationsState.empty;
    }

    final generation = ++_generation;
    Future.microtask(() => _load(generation));
    return const LocationsState(loading: true);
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

      await _repo.ensureDefault(profile.companyId);
      final items = await _repo.listForCompany(profile.companyId);
      if (generation != _generation) return;
      state = LocationsState(items: items);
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
    String address = '',
    String city = '',
    String notes = '',
    bool isDefault = false,
  }) async {
    await _mutate(() async {
      final cloud = ref.read(supabaseConfiguredProvider);
      if (!cloud) {
        final created = CompanyLocation(
          id: 'loc-${DateTime.now().millisecondsSinceEpoch}',
          companyId: 'local',
          name: name.trim(),
          address: address.trim(),
          city: city.trim(),
          notes: notes.trim(),
          isDefault: isDefault || state.items.isEmpty,
        );
        var items = [...state.items];
        if (created.isDefault) {
          items = [
            for (final l in items) l.copyWith(isDefault: false),
          ];
        }
        items = [...items, created]
          ..sort((a, b) => a.name.compareTo(b.name));
        state = state.copyWith(items: items);
        await _repo.saveAllLocal(items);
        return;
      }

      final companyId = await _companyId();
      await _repo.create(
        companyId: companyId,
        name: name,
        address: address,
        city: city,
        notes: notes,
        isDefault: isDefault,
      );
      final items = await _repo.listForCompany(companyId);
      state = state.copyWith(items: items);
    });
  }

  Future<void> updateLocation(CompanyLocation location) async {
    await _mutate(() async {
      final cloud = ref.read(supabaseConfiguredProvider);
      if (!cloud) {
        var items = [
          for (final l in state.items)
            if (l.id == location.id) location else l,
        ];
        if (location.isDefault) {
          items = [
            for (final l in items)
              l.id == location.id ? location : l.copyWith(isDefault: false),
          ];
        }
        items.sort((a, b) => a.name.compareTo(b.name));
        state = state.copyWith(items: items);
        await _repo.saveAllLocal(items);
        return;
      }

      await _repo.update(location);
      final companyId = await _companyId();
      final items = await _repo.listForCompany(companyId);
      state = state.copyWith(items: items);
    });
  }

  Future<void> setDefault(String locationId) async {
    await _mutate(() async {
      final cloud = ref.read(supabaseConfiguredProvider);
      if (!cloud) {
        final items = [
          for (final l in state.items)
            l.copyWith(isDefault: l.id == locationId),
        ];
        state = state.copyWith(items: items);
        await _repo.saveAllLocal(items);
        return;
      }

      final companyId = await _companyId();
      await _repo.setDefault(companyId: companyId, locationId: locationId);
      final items = await _repo.listForCompany(companyId);
      state = state.copyWith(items: items);
    });
  }

  Future<void> deleteLocation(CompanyLocation location) async {
    await _mutate(() async {
      final cloud = ref.read(supabaseConfiguredProvider);
      if (!cloud) {
        if (state.items.length <= 1) {
          throw LocationInUseException(
            'Nu poți șterge ultima locație a firmei.',
          );
        }
        if (location.isDefault) {
          throw LocationInUseException(
            'Setează altă locație ca implicită înainte de a o șterge pe aceasta.',
          );
        }
        final items = [
          for (final l in state.items)
            if (l.id != location.id) l,
        ];
        state = state.copyWith(items: items);
        await _repo.saveAllLocal(items);
        return;
      }

      await _repo.delete(location);
      final companyId = await _companyId();
      final items = await _repo.listForCompany(companyId);
      state = state.copyWith(items: items);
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

final locationsProvider =
    NotifierProvider<LocationsNotifier, LocationsState>(
  LocationsNotifier.new,
);

final companyLocationsProvider = Provider<List<CompanyLocation>>((ref) {
  return ref.watch(locationsProvider).items;
});

final defaultLocationProvider = Provider<CompanyLocation?>((ref) {
  return ref.watch(locationsProvider).defaultLocation;
});
