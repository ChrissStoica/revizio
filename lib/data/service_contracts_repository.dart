import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/service_contract.dart';

class ServiceContractsRepository {
  ServiceContractsRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<ServiceContract>> listMine() async {
    try {
      await _db.rpc('sync_expired_service_contracts');
    } catch (_) {
      // Soft sync is best-effort.
    }
    final rows = await _db
        .from('service_contracts')
        .select()
        .order('updated_at', ascending: false);
    return (rows as List<dynamic>)
        .map(
          (e) => ServiceContract.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<ServiceContract> create({
    required String providerCompanyId,
    required String title,
    required DateTime startDate,
    DateTime? endDate,
    String? locationId,
    String? beneficiaryServiceTypeId,
    String? trackedServiceId,
    String referenceCode = '',
    String renewalMode = 'none',
    int? renewalMonths,
    String notes = '',
    bool activate = false,
  }) async {
    final row = await _db.rpc(
      'create_service_contract',
      params: {
        'p_provider_company_id': providerCompanyId,
        'p_title': title,
        'p_start_date': startDate.toIso8601String().split('T').first,
        'p_end_date': endDate?.toIso8601String().split('T').first,
        'p_location_id': locationId,
        'p_beneficiary_service_type_id': beneficiaryServiceTypeId,
        'p_tracked_service_id': trackedServiceId,
        'p_reference_code': referenceCode,
        'p_renewal_mode': renewalMode,
        'p_renewal_months': renewalMonths,
        'p_notes': notes,
        'p_activate': activate,
      },
    );
    return ServiceContract.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceContract> update({
    required String contractId,
    String? title,
    String? referenceCode,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? renewalMode,
    int? renewalMonths,
    String? notes,
  }) async {
    final row = await _db.rpc(
      'update_service_contract',
      params: {
        'p_contract_id': contractId,
        'p_title': title,
        'p_reference_code': referenceCode,
        'p_start_date': startDate?.toIso8601String().split('T').first,
        'p_end_date': endDate?.toIso8601String().split('T').first,
        'p_renewal_mode': renewalMode,
        'p_renewal_months': renewalMonths,
        'p_notes': notes,
        'p_clear_end_date': clearEndDate,
      },
    );
    return ServiceContract.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceContract> activate(String contractId) async {
    final row = await _db.rpc(
      'activate_service_contract',
      params: {'p_contract_id': contractId},
    );
    return ServiceContract.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ServiceContract> terminate(String contractId) async {
    final row = await _db.rpc(
      'terminate_service_contract',
      params: {'p_contract_id': contractId},
    );
    return ServiceContract.fromJson(Map<String, dynamic>.from(row as Map));
  }
}
