import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/tracked_service.dart';
import 'local_store.dart';
import 'service_types_repository.dart';

/// Cloud + local access for [TrackedService].
///
/// Cloud paths always set `company_id` from the authenticated profile
/// (passed in by the caller). RLS also enforces `get_my_company_id()`.
class TrackedServicesRepository {
  TrackedServicesRepository({
    this.client,
    this.localStore,
    ServiceTypesRepository? serviceTypes,
  }) : _serviceTypes = serviceTypes ?? ServiceTypesRepository(client: client);

  final SupabaseClient? client;
  final LocalStore? localStore;
  final ServiceTypesRepository _serviceTypes;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  // ---------------------------------------------------------------------------
  // Cloud
  // ---------------------------------------------------------------------------

  Future<List<TrackedService>> list() async {
    final rows = await _db
        .from('tracked_services')
        .select('*, service_types(name), locations(name)')
        .order('title');
    return (rows as List<dynamic>)
        .map(
          (e) => TrackedService.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<int> count() async {
    final rows = await _db.from('tracked_services').select('id');
    return (rows as List<dynamic>).length;
  }

  Future<TrackedService> create({
    required String companyId,
    required TrackedService draft,
  }) async {
    final typeId = await _resolveTypeId(companyId, draft);
    final payload = draft.toSupabaseJson(includeId: false)
      ..['company_id'] = companyId
      ..['service_type_id'] = typeId
      ..remove('id');

    final row = await _db
        .from('tracked_services')
        .insert(payload)
        .select('*, service_types(name), locations(name)')
        .single();
    return TrackedService.fromJson(Map<String, dynamic>.from(row));
  }

  Future<TrackedService> update({
    required String companyId,
    required TrackedService service,
  }) async {
    final typeId = await _resolveTypeId(companyId, service);
    final payload = service.toSupabaseJson(includeId: false)
      ..remove('company_id')
      ..['service_type_id'] = typeId
      ..['location_id'] = service.locationId;

    final row = await _db
        .from('tracked_services')
        .update(payload)
        .eq('id', service.id)
        .select('*, service_types(name), locations(name)')
        .single();
    return TrackedService.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> delete(String serviceId) async {
    await _db.from('tracked_services').delete().eq('id', serviceId);
  }

  Future<String?> _resolveTypeId(String companyId, TrackedService draft) async {
    if (draft.serviceTypeId?.trim().isNotEmpty == true) {
      return draft.serviceTypeId;
    }
    final name = draft.serviceTypeName.trim();
    if (name.isEmpty) return null;
    return _serviceTypes.ensureByName(
      companyId: companyId,
      name: name,
      defaultRecurrenceMonths: draft.recurrenceMonths,
      defaultNotificationDays: draft.notificationDays,
    );
  }

  // ---------------------------------------------------------------------------
  // Local fallback
  // ---------------------------------------------------------------------------

  List<TrackedService> listLocal() {
    final store = localStore;
    if (store == null) {
      throw StateError('LocalStore is required for local mode.');
    }
    return store.loadTrackedServices();
  }

  Future<void> saveAllLocal(List<TrackedService> services) async {
    final store = localStore;
    if (store == null) {
      throw StateError('LocalStore is required for local mode.');
    }
    await store.saveTrackedServices(services);
  }
}
