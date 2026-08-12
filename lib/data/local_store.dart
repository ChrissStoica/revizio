import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/customer.dart';
import '../models/service_revision.dart';
import 'mock_data.dart';

/// Local preferences + legacy business cache.
///
/// When Supabase is configured and the user is authenticated, cloud is the
/// source of truth. This store keeps:
/// - optional legacy customers/revisions for one-time migration
/// - migration completion flags per company
/// - local-only demo seed when Supabase is not configured
class LocalStore {
  LocalStore(this._prefs);

  static const customersKey = 'revizio_customers';
  static const revisionsKey = 'revizio_revisions';
  static const cloudMigrationPrefix = 'revizio_cloud_migrated_v1_';

  final SharedPreferences _prefs;

  static Future<LocalStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStore(prefs);
  }

  bool get hasPersistedBusinessData =>
      _prefs.containsKey(customersKey) || _prefs.containsKey(revisionsKey);

  bool isCloudMigrationDone(String companyId) {
    return _prefs.getBool('$cloudMigrationPrefix$companyId') ?? false;
  }

  Future<void> markCloudMigrationDone(String companyId) {
    return _prefs.setBool('$cloudMigrationPrefix$companyId', true);
  }

  /// Loads customers without falling back to [MockData].
  List<Customer> loadCustomersRaw() {
    final raw = _prefs.getString(customersKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Customer.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Loads revisions without falling back to [MockData].
  List<ServiceRevision> loadRevisionsRaw() {
    final raw = _prefs.getString(revisionsKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ServiceRevision.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<Customer> loadCustomers() {
    final raw = _prefs.getString(customersKey);
    if (raw == null) {
      return List<Customer>.from(MockData.customers);
    }
    return loadCustomersRaw();
  }

  List<ServiceRevision> loadRevisions() {
    final raw = _prefs.getString(revisionsKey);
    if (raw == null) {
      return List<ServiceRevision>.from(MockData.revisions);
    }
    return loadRevisionsRaw();
  }

  /// Seeds mock data once for **local-only** development (no Supabase).
  Future<({List<Customer> customers, List<ServiceRevision> revisions})>
      loadOrSeed() async {
    if (!hasPersistedBusinessData) {
      final customers = List<Customer>.from(MockData.customers);
      final revisions = List<ServiceRevision>.from(MockData.revisions);
      await saveAll(customers: customers, revisions: revisions);
      return (customers: customers, revisions: revisions);
    }
    return (customers: loadCustomersRaw(), revisions: loadRevisionsRaw());
  }

  Future<void> saveAll({
    required List<Customer> customers,
    required List<ServiceRevision> revisions,
  }) async {
    await Future.wait([
      saveCustomers(customers),
      saveRevisions(revisions),
    ]);
  }

  Future<void> saveCustomers(List<Customer> customers) async {
    final encoded = jsonEncode(customers.map((c) => c.toJson()).toList());
    await _prefs.setString(customersKey, encoded);
  }

  Future<void> saveRevisions(List<ServiceRevision> revisions) async {
    final encoded = jsonEncode(revisions.map((r) => r.toJson()).toList());
    await _prefs.setString(revisionsKey, encoded);
  }
}
