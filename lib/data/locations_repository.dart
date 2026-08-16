import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/location.dart';
import 'local_store.dart';

class LocationInUseException implements Exception {
  LocationInUseException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Cloud + local access for [CompanyLocation].
class LocationsRepository {
  LocationsRepository({
    this.client,
    this.localStore,
  });

  final SupabaseClient? client;
  final LocalStore? localStore;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<CompanyLocation>> listForCompany(String companyId) async {
    final rows = await _db
        .from('locations')
        .select()
        .eq('company_id', companyId)
        .order('is_default', ascending: false)
        .order('name');
    return (rows as List<dynamic>)
        .map(
          (e) =>
              CompanyLocation.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<CompanyLocation?> defaultForCompany(String companyId) async {
    final items = await listForCompany(companyId);
    for (final loc in items) {
      if (loc.isDefault) return loc;
    }
    return items.isEmpty ? null : items.first;
  }

  Future<CompanyLocation> ensureDefault(String companyId) async {
    final existing = await defaultForCompany(companyId);
    if (existing != null) return existing;
    return create(
      companyId: companyId,
      name: 'Locație principală',
      isDefault: true,
    );
  }

  Future<CompanyLocation> create({
    required String companyId,
    required String name,
    String address = '',
    String city = '',
    String notes = '',
    bool isDefault = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Location name is required');
    }

    if (isDefault) {
      await _clearDefaults(companyId);
    }

    final existing = await listForCompany(companyId);
    final makeDefault = isDefault || existing.isEmpty;

    final row = await _db
        .from('locations')
        .insert({
          'company_id': companyId,
          'name': trimmed,
          'address': address.trim(),
          'city': city.trim(),
          'notes': notes.trim(),
          'is_default': makeDefault,
        })
        .select()
        .single();
    return CompanyLocation.fromJson(Map<String, dynamic>.from(row));
  }

  Future<CompanyLocation> update(CompanyLocation location) async {
    final trimmed = location.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Location name is required');
    }

    if (location.isDefault) {
      await _clearDefaults(location.companyId, exceptId: location.id);
    }

    final row = await _db
        .from('locations')
        .update({
          'name': trimmed,
          'address': location.address.trim(),
          'city': location.city.trim(),
          'notes': location.notes.trim(),
          'is_default': location.isDefault,
        })
        .eq('id', location.id)
        .eq('company_id', location.companyId)
        .select()
        .single();
    return CompanyLocation.fromJson(Map<String, dynamic>.from(row));
  }

  Future<CompanyLocation> setDefault({
    required String companyId,
    required String locationId,
  }) async {
    await _clearDefaults(companyId);
    final row = await _db
        .from('locations')
        .update({'is_default': true})
        .eq('id', locationId)
        .eq('company_id', companyId)
        .select()
        .single();
    return CompanyLocation.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> delete(CompanyLocation location) async {
    final items = await listForCompany(location.companyId);
    if (items.length <= 1) {
      throw LocationInUseException(
        'Nu poți șterge ultima locație a firmei.',
      );
    }
    if (location.isDefault) {
      throw LocationInUseException(
        'Setează altă locație ca implicită înainte de a o șterge pe aceasta.',
      );
    }

    await _db
        .from('locations')
        .delete()
        .eq('id', location.id)
        .eq('company_id', location.companyId);
  }

  Future<void> _clearDefaults(String companyId, {String? exceptId}) async {
    var query = _db
        .from('locations')
        .update({'is_default': false})
        .eq('company_id', companyId)
        .eq('is_default', true);
    if (exceptId != null) {
      query = query.neq('id', exceptId);
    }
    await query;
  }

  // ---------------------------------------------------------------------------
  // Local
  // ---------------------------------------------------------------------------

  List<CompanyLocation> listLocal() {
    final store = localStore;
    if (store == null) {
      throw StateError('LocalStore is required for local mode.');
    }
    return store.loadLocations();
  }

  Future<void> saveAllLocal(List<CompanyLocation> locations) async {
    final store = localStore;
    if (store == null) {
      throw StateError('LocalStore is required for local mode.');
    }
    await store.saveLocations(locations);
  }
}
