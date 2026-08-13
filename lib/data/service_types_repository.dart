import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/service_type.dart';

class ServiceTypeInUseException implements Exception {
  ServiceTypeInUseException(this.name, this.usageCount);

  final String name;
  final int usageCount;

  @override
  String toString() =>
      'Service type "$name" is used by $usageCount revision(s)';
}

class ServiceTypesRepository {
  ServiceTypesRepository({this.client});

  final SupabaseClient? client;

  /// Defaults used for local-only mode and as onboarding templates.
  static const defaultCatalog = <({
    String name,
    int months,
    int notifyDays,
  })>[
    (name: 'Verificare instalație împământare', months: 12, notifyDays: 30),
    (name: 'Verificare instalație electrică', months: 12, notifyDays: 30),
    (name: 'Verificare centrală termică', months: 12, notifyDays: 30),
    (name: 'Verificare pompe', months: 12, notifyDays: 30),
    (name: 'Verificare extinctoare', months: 12, notifyDays: 30),
  ];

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

  Future<List<ServiceType>> listActiveForCompany(String companyId) async {
    final all = await listForCompany(companyId);
    return all.where((t) => t.active).toList(growable: false);
  }

  Future<int> countForCompany(String companyId) async {
    final rows = await _db
        .from('service_types')
        .select('id')
        .eq('company_id', companyId);
    return (rows as List<dynamic>).length;
  }

  Future<int> usageCount(String serviceTypeId) async {
    final legacy = await _db
        .from('service_revisions')
        .select('id')
        .eq('service_type_id', serviceTypeId);
    final tracked = await _db
        .from('tracked_services')
        .select('id')
        .eq('service_type_id', serviceTypeId);
    return (legacy as List<dynamic>).length + (tracked as List<dynamic>).length;
  }

  Future<ServiceType> create({
    required String companyId,
    required String name,
    required int defaultRecurrenceMonths,
    required int defaultNotificationDays,
    bool active = true,
  }) async {
    final row = await _db
        .from('service_types')
        .insert({
          'company_id': companyId,
          'name': name.trim(),
          'default_recurrence_months': defaultRecurrenceMonths,
          'default_notification_days': defaultNotificationDays,
          'active': active,
        })
        .select()
        .single();
    return ServiceType.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ServiceType> update(ServiceType type) async {
    final row = await _db
        .from('service_types')
        .update({
          'name': type.name.trim(),
          'default_recurrence_months': type.defaultRecurrenceMonths,
          'default_notification_days': type.defaultNotificationDays,
          'active': type.active,
        })
        .eq('id', type.id)
        .select()
        .single();
    return ServiceType.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ServiceType> setActive({
    required String id,
    required bool active,
  }) async {
    final row = await _db
        .from('service_types')
        .update({'active': active})
        .eq('id', id)
        .select()
        .single();
    return ServiceType.fromJson(Map<String, dynamic>.from(row));
  }

  /// Deletes only when unused. Prefer deactivate for types in use.
  Future<void> deleteIfUnused(ServiceType type) async {
    final used = await usageCount(type.id);
    if (used > 0) {
      throw ServiceTypeInUseException(type.name, used);
    }
    await _db.from('service_types').delete().eq('id', type.id);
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

    final created = await create(
      companyId: companyId,
      name: trimmed,
      defaultRecurrenceMonths: defaultRecurrenceMonths,
      defaultNotificationDays: defaultNotificationDays,
    );
    return created.id;
  }

  /// For companies created before default seeding existed.
  Future<void> ensureDefaultsIfEmpty(String companyId) async {
    final count = await countForCompany(companyId);
    if (count > 0) return;
    try {
      await _db.rpc('ensure_default_service_types');
    } catch (_) {
      for (final item in defaultCatalog) {
        await ensureByName(
          companyId: companyId,
          name: item.name,
          defaultRecurrenceMonths: item.months,
          defaultNotificationDays: item.notifyDays,
        );
      }
    }
  }
}
