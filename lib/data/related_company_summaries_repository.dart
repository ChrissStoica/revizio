import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';

/// Safe display-name map for companies related to the caller (RPC-backed).
class RelatedCompanySummariesRepository {
  RelatedCompanySummariesRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<Map<String, String>> summariesFor(Iterable<String> companyIds) async {
    final ids = companyIds
        .where((e) => e.trim().isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (ids.isEmpty) return const {};

    try {
      final rows = await _db.rpc(
        'get_related_company_summaries',
        params: {'p_company_ids': ids},
      );
      final map = <String, String>{};
      for (final row in rows as List<dynamic>) {
        final m = Map<String, dynamic>.from(row as Map);
        final id = m['company_id']?.toString();
        final name = m['display_name']?.toString().trim() ?? '';
        if (id != null && id.isNotEmpty && name.isNotEmpty) {
          map[id] = name;
        }
      }
      return map;
    } catch (_) {
      return const {};
    }
  }
}
