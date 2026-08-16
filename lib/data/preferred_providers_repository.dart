import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/preferred_provider.dart';

class PreferredProvidersRepository {
  PreferredProvidersRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<PreferredProvider>> listForBeneficiary(String companyId) async {
    final rows = await _db
        .from('preferred_providers')
        .select()
        .eq('beneficiary_company_id', companyId)
        .order('created_at');
    return (rows as List<dynamic>)
        .map(
          (e) => PreferredProvider.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<PreferredProvider> upsert({
    required String beneficiaryCompanyId,
    required String providerCompanyId,
    required String beneficiaryServiceTypeId,
    String? locationId,
    String notes = '',
  }) async {
    if (beneficiaryCompanyId == providerCompanyId) {
      throw StateError('Nu poți seta propria firmă ca prestator preferat.');
    }

    // Prefer update-in-place when a row already exists for this scope.
    var query = _db
        .from('preferred_providers')
        .select()
        .eq('beneficiary_company_id', beneficiaryCompanyId)
        .eq('beneficiary_service_type_id', beneficiaryServiceTypeId);
    query = locationId == null || locationId.isEmpty
        ? query.isFilter('location_id', null)
        : query.eq('location_id', locationId);

    final existing = await query.maybeSingle();

    if (existing != null) {
      final id = existing['id'] as String;
      final row = await _db
          .from('preferred_providers')
          .update({
            'provider_company_id': providerCompanyId,
            'active': true,
            'notes': notes,
          })
          .eq('id', id)
          .eq('beneficiary_company_id', beneficiaryCompanyId)
          .select()
          .single();
      return PreferredProvider.fromJson(Map<String, dynamic>.from(row));
    }

    final row = await _db
        .from('preferred_providers')
        .insert({
          'beneficiary_company_id': beneficiaryCompanyId,
          'provider_company_id': providerCompanyId,
          'beneficiary_service_type_id': beneficiaryServiceTypeId,
          'location_id':
              (locationId == null || locationId.isEmpty) ? null : locationId,
          'active': true,
          'notes': notes,
        })
        .select()
        .single();
    return PreferredProvider.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> remove({
    required String beneficiaryCompanyId,
    required String preferredId,
  }) async {
    await _db
        .from('preferred_providers')
        .delete()
        .eq('id', preferredId)
        .eq('beneficiary_company_id', beneficiaryCompanyId);
  }

  Future<List<ProviderLinkCandidate>> searchProviders(String query) async {
    final rows = await _db.rpc(
      'search_providers_for_link',
      params: {
        'p_query': query.trim(),
        'p_limit': 15,
      },
    );
    return (rows as List<dynamic>)
        .map(
          (e) => ProviderLinkCandidate.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  /// Attach minimal display names for known provider company ids.
  Future<Map<String, ProviderLinkCandidate>> fetchProviderSummaries(
    Iterable<String> companyIds,
  ) async {
    final ids = companyIds.toSet().where((e) => e.isNotEmpty).toList();
    if (ids.isEmpty) return {};

    final summaries = await _db.rpc(
      'get_provider_link_summaries',
      params: {'p_company_ids': ids},
    );
    final map = <String, ProviderLinkCandidate>{};
    for (final row in (summaries as List<dynamic>)) {
      final c = ProviderLinkCandidate.fromJson(
        Map<String, dynamic>.from(row as Map),
      );
      map[c.companyId] = c;
    }
    return map;
  }
}
