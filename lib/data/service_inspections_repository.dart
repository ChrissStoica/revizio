import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../core/utils/date_math.dart';
import '../models/inspection_operational_status.dart';
import '../models/service_inspection.dart';
import '../models/tracked_service.dart';
import 'local_store.dart';

/// Cloud + local access for [ServiceInspection].
///
/// Mutating methods never accept a free-form company id from UI for isolation:
/// callers pass the company id from the authenticated profile; RLS re-checks.
class ServiceInspectionsRepository {
  ServiceInspectionsRepository({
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

  Future<List<ServiceInspection>> list() async {
    final rows = await _db
        .from('service_inspections')
        .select()
        .order('due_date');
    return (rows as List<dynamic>)
        .map(
          (e) =>
              ServiceInspection.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<int> count() async {
    final rows = await _db.from('service_inspections').select('id');
    return (rows as List<dynamic>).length;
  }

  Future<ServiceInspection> create({
    required String companyId,
    required ServiceInspection draft,
  }) async {
    final payload = draft.toSupabaseJson(includeId: false)
      ..['company_id'] = companyId
      ..remove('id');

    final row = await _db
        .from('service_inspections')
        .insert(payload)
        .select()
        .single();
    return ServiceInspection.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ServiceInspection> update({
    required String companyId,
    required ServiceInspection inspection,
  }) async {
    final payload = inspection.toSupabaseJson(includeId: false)
      ..remove('company_id')
      ..['company_id'] = companyId;

    final row = await _db
        .from('service_inspections')
        .update(payload)
        .eq('id', inspection.id)
        .select()
        .single();
    return ServiceInspection.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> delete(String inspectionId) async {
    await _db.from('service_inspections').delete().eq('id', inspectionId);
  }

  Future<ServiceInspection> markContacted({
    required String companyId,
    required String inspectionId,
    String contactNotes = '',
    DateTime? contactedAt,
  }) async {
    final at = contactedAt ?? DateTime.now().toUtc();
    final row = await _db
        .from('service_inspections')
        .update({
          'status': InspectionOperationalStatus.contacted.dbValue,
          'contacted_at': at.toIso8601String(),
          'contact_notes': contactNotes,
        })
        .eq('id', inspectionId)
        .eq('company_id', companyId)
        .select()
        .single();
    return ServiceInspection.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ServiceInspection> schedule({
    required String companyId,
    required String inspectionId,
    required DateTime scheduledDate,
    String notes = '',
  }) async {
    final row = await _db
        .from('service_inspections')
        .update({
          'status': InspectionOperationalStatus.scheduled.dbValue,
          'scheduled_date': scheduledDate.toUtc().toIso8601String(),
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        })
        .eq('id', inspectionId)
        .eq('company_id', companyId)
        .select()
        .single();
    return ServiceInspection.fromJson(Map<String, dynamic>.from(row));
  }

  /// Marks completed and creates the next open inspection.
  Future<({ServiceInspection completed, ServiceInspection next})> complete({
    required String companyId,
    required ServiceInspection inspection,
    required TrackedService service,
    required DateTime completedDate,
    String notes = '',
  }) async {
    final completedPayload = inspection
        .copyWith(
          companyId: companyId,
          status: InspectionOperationalStatus.completed,
          completedDate: dateOnly(completedDate),
          notes: notes.trim().isEmpty ? inspection.notes : notes.trim(),
        )
        .toSupabaseJson(includeId: false)
      ..remove('company_id')
      ..['company_id'] = companyId;

    final completedRow = await _db
        .from('service_inspections')
        .update(completedPayload)
        .eq('id', inspection.id)
        .eq('company_id', companyId)
        .select()
        .single();
    final completed = ServiceInspection.fromJson(
      Map<String, dynamic>.from(completedRow),
    );

    final nextDue = addCalendarMonths(
      dateOnly(completedDate),
      service.recurrenceMonths,
    );
    final nextDraft = ServiceInspection(
      id: '',
      companyId: companyId,
      trackedServiceId: service.id,
      dueDate: nextDue,
      status: InspectionOperationalStatus.toContact,
    );
    final next = await create(companyId: companyId, draft: nextDraft);
    return (completed: completed, next: next);
  }

  // ---------------------------------------------------------------------------
  // Local fallback
  // ---------------------------------------------------------------------------

  List<ServiceInspection> listLocal() {
    final store = localStore;
    if (store == null) {
      throw StateError('LocalStore is required for local mode.');
    }
    return store.loadInspections();
  }

  Future<void> saveAllLocal(List<ServiceInspection> inspections) async {
    final store = localStore;
    if (store == null) {
      throw StateError('LocalStore is required for local mode.');
    }
    await store.saveInspections(inspections);
  }
}
