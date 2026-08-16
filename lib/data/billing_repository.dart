import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/billing.dart';

class BillingRepository {
  BillingRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<BillingPlan>> listPublicPlans() async {
    final rows = await _db
        .from('billing_plans')
        .select()
        .eq('is_public', true)
        .order('sort_order');
    return (rows as List<dynamic>)
        .map((e) => BillingPlan.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<CompanySubscription> ensureMySubscription() async {
    final row = await _db.rpc('ensure_my_company_subscription');
    final base =
        CompanySubscription.fromJson(Map<String, dynamic>.from(row as Map));
    final joined = await _db
        .from('company_subscriptions')
        .select('*, billing_plans(*)')
        .eq('id', base.id)
        .maybeSingle();
    if (joined == null) return base;
    return CompanySubscription.fromJson(Map<String, dynamic>.from(joined));
  }

  Future<CompanyUsageCounts> usageCounts() async {
    final row = await _db.rpc('get_my_usage_counts');
    return CompanyUsageCounts.fromJson(Map<String, dynamic>.from(row as Map));
  }
}
