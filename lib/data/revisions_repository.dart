import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/service_revision.dart';
import 'service_types_repository.dart';

class RevisionsRepository {
  RevisionsRepository({
    this.client,
    ServiceTypesRepository? serviceTypes,
  }) : _serviceTypes = serviceTypes ?? ServiceTypesRepository(client: client);

  final SupabaseClient? client;
  final ServiceTypesRepository _serviceTypes;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<ServiceRevision>> list() async {
    final rows = await _db
        .from('service_revisions')
        .select('*, service_types(name)')
        .order('next_inspection_date');
    return (rows as List<dynamic>)
        .map(
          (e) => ServiceRevision.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<int> count() async {
    final rows = await _db.from('service_revisions').select('id');
    return (rows as List<dynamic>).length;
  }

  Future<ServiceRevision> create({
    required String companyId,
    required ServiceRevision draft,
  }) async {
    final typeId = draft.serviceTypeId?.trim().isNotEmpty == true
        ? draft.serviceTypeId
        : (draft.category.trim().isEmpty
            ? null
            : await _serviceTypes.ensureByName(
                companyId: companyId,
                name: draft.category,
                defaultRecurrenceMonths: draft.recurrenceMonths,
              ));

    final payload = draft.toSupabaseJson(includeId: false)
      ..['company_id'] = companyId
      ..['service_type_id'] = typeId
      ..remove('id');

    final row = await _db
        .from('service_revisions')
        .insert(payload)
        .select('*, service_types(name)')
        .single();
    return ServiceRevision.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ServiceRevision> update({
    required String companyId,
    required ServiceRevision revision,
  }) async {
    final typeId = revision.serviceTypeId?.trim().isNotEmpty == true
        ? revision.serviceTypeId
        : (revision.category.trim().isEmpty
            ? null
            : await _serviceTypes.ensureByName(
                companyId: companyId,
                name: revision.category,
                defaultRecurrenceMonths: revision.recurrenceMonths,
              ));

    final payload = revision.toSupabaseJson(includeId: false)
      ..remove('company_id')
      ..['service_type_id'] = typeId;

    final row = await _db
        .from('service_revisions')
        .update(payload)
        .eq('id', revision.id)
        .select('*, service_types(name)')
        .single();
    return ServiceRevision.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> delete(String revisionId) async {
    await _db.from('service_revisions').delete().eq('id', revisionId);
  }

  Future<ServiceRevision> markContacted(String revisionId) async {
    final row = await _db
        .from('service_revisions')
        .update({'contacted': true})
        .eq('id', revisionId)
        .select('*, service_types(name)')
        .single();
    return ServiceRevision.fromJson(Map<String, dynamic>.from(row));
  }
}
