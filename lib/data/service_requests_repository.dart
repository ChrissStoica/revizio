import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/service_request.dart';
import 'related_company_summaries_repository.dart';

class ServiceRequestsRepository {
  ServiceRequestsRepository({
    this.client,
    RelatedCompanySummariesRepository? summaries,
  }) : _summaries =
            summaries ?? RelatedCompanySummariesRepository(client: client);

  final SupabaseClient? client;
  final RelatedCompanySummariesRepository _summaries;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<ServiceRequest>> listMine() async {
    final rows = await _db
        .from('service_requests')
        .select()
        .order('created_at', ascending: false);
    final items = (rows as List<dynamic>)
        .map(
          (e) => ServiceRequest.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    final ids = <String>{
      for (final r in items) ...[r.beneficiaryCompanyId, r.providerCompanyId],
    };
    final names = await _summaries.summariesFor(ids);
    return [
      for (final r in items)
        r.copyWith(
          providerDisplayName:
              names[r.providerCompanyId] ?? r.providerDisplayName,
          beneficiaryDisplayName:
              names[r.beneficiaryCompanyId] ?? r.beneficiaryDisplayName,
        ),
    ];
  }

  Future<ServiceRequest> create({
    required String trackedServiceId,
    required String serviceInspectionId,
    required String providerCompanyId,
    required DateTime requestedAt,
    String beneficiaryMessage = '',
    String? locationId,
    String? beneficiaryServiceTypeId,
  }) async {
    final row = await _db.rpc(
      'create_service_request',
      params: {
        'p_tracked_service_id': trackedServiceId,
        'p_service_inspection_id': serviceInspectionId,
        'p_provider_company_id': providerCompanyId,
        'p_requested_at': requestedAt.toUtc().toIso8601String(),
        'p_beneficiary_message': beneficiaryMessage,
        'p_location_id': locationId,
        'p_beneficiary_service_type_id': beneficiaryServiceTypeId,
      },
    );
    return ServiceRequest.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceRequest> accept({
    required String requestId,
    String providerMessage = '',
  }) async {
    final row = await _db.rpc(
      'accept_service_request',
      params: {
        'p_request_id': requestId,
        'p_provider_message': providerMessage,
      },
    );
    return ServiceRequest.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceRequest> reject({
    required String requestId,
    String providerMessage = '',
  }) async {
    final row = await _db.rpc(
      'reject_service_request',
      params: {
        'p_request_id': requestId,
        'p_provider_message': providerMessage,
      },
    );
    return ServiceRequest.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceRequest> proposeDate({
    required String requestId,
    required DateTime proposedAt,
    String providerMessage = '',
  }) async {
    final row = await _db.rpc(
      'propose_service_request_date',
      params: {
        'p_request_id': requestId,
        'p_proposed_at': proposedAt.toUtc().toIso8601String(),
        'p_provider_message': providerMessage,
      },
    );
    return ServiceRequest.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceRequest> cancel({required String requestId}) async {
    final row = await _db.rpc(
      'cancel_service_request',
      params: {'p_request_id': requestId},
    );
    return ServiceRequest.fromJson(Map<String, dynamic>.from(row as Map));
  }
}
