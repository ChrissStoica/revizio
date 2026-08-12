import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/customer.dart';
import '../models/service_revision.dart';
import 'mock_data.dart';

/// Local persistence for customers and revisions via SharedPreferences.
///
/// On first launch (no saved payload), seeds once from [MockData] for demo.
/// After that, SharedPreferences is the source of truth.
class LocalStore {
  LocalStore(this._prefs);

  static const customersKey = 'revizio_customers';
  static const revisionsKey = 'revizio_revisions';

  final SharedPreferences _prefs;

  static Future<LocalStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStore(prefs);
  }

  bool get hasSavedData =>
      _prefs.containsKey(customersKey) && _prefs.containsKey(revisionsKey);

  List<Customer> loadCustomers() {
    final raw = _prefs.getString(customersKey);
    if (raw == null) {
      return List<Customer>.from(MockData.customers);
    }
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Customer.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<ServiceRevision> loadRevisions() {
    final raw = _prefs.getString(revisionsKey);
    if (raw == null) {
      return List<ServiceRevision>.from(MockData.revisions);
    }
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ServiceRevision.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Loads saved data, or seeds mock data once when nothing is stored yet.
  Future<({List<Customer> customers, List<ServiceRevision> revisions})>
      loadOrSeed() async {
    if (!hasSavedData) {
      final customers = List<Customer>.from(MockData.customers);
      final revisions = List<ServiceRevision>.from(MockData.revisions);
      await saveAll(customers: customers, revisions: revisions);
      return (customers: customers, revisions: revisions);
    }
    return (customers: loadCustomers(), revisions: loadRevisions());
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
