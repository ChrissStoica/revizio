import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/service_type.dart';

/// Ensures service types exist for a company (no UI — used by revisions CRUD).
class ServiceTypesRepository {
  ServiceTypesRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<ServiceType>> listForCompany(String companyId) async {
    final rows = await _db
        .from('service_types')
        .select()
        .eq('company_id', companyId)
        .order('name');
    return (rows as List<dynamic>)
        .map((e) => ServiceType.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Returns existing type id for [name], or creates an active type.
  Future<String> ensureByName({
    required String companyId,
    required String name,
    int defaultRecurrenceMonths = 12,
    int defaultNotificationDays = 30,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Service type name is required');
    }

    final existing = await _db
        .from('service_types')
        .select('id')
        .eq('company_id', companyId)
        .eq('name', trimmed)
        .maybeSingle();
    if (existing != null) {
      return existing['id'] as String;
    }

    final inserted = await _db
        .from('service_types')
        .insert({
          'company_id': companyId,
          'name': trimmed,
          'default_recurrence_months': defaultRecurrenceMonths,
          'default_notification_days': defaultNotificationDays,
          'active': true,
        })
        .select('id')
        .single();
    return inserted['id'] as String;
  }
}
