import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/marketplace_provider.dart';

class MarketplaceRepository {
  MarketplaceRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<MarketplaceSearchHit>> search({
    String? serviceQuery,
    String? city,
    String? providerName,
    int limit = 20,
  }) async {
    final rows = await _db.rpc(
      'search_marketplace_providers',
      params: {
        'p_service_query': serviceQuery?.trim().isEmpty == true
            ? null
            : serviceQuery?.trim(),
        'p_city': city?.trim().isEmpty == true ? null : city?.trim(),
        'p_provider_name': providerName?.trim().isEmpty == true
            ? null
            : providerName?.trim(),
        'p_limit': limit,
      },
    );
    return (rows as List<dynamic>)
        .map(
          (e) => MarketplaceSearchHit.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<MarketplaceProviderDetail> getDetail(String providerCompanyId) async {
    final row = await _db.rpc(
      'get_marketplace_provider_detail',
      params: {'p_provider_company_id': providerCompanyId},
    );
    if (row is Map) {
      return MarketplaceProviderDetail.fromJson(
        Map<String, dynamic>.from(row),
      );
    }
    throw StateError('Unexpected marketplace detail response.');
  }
}
