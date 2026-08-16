import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/customer.dart';
import '../models/location.dart';
import '../models/service_inspection.dart';
import '../models/service_revision.dart';
import '../models/tracked_service.dart';
import 'legacy_revision_converter.dart';
import 'mock_data.dart';

/// Local preferences + legacy business cache.
///
/// When Supabase is configured and the user is authenticated, cloud is the
/// source of truth. This store keeps:
/// - customers + tracked services + inspections + locations (local mode)
/// - optional legacy revisions for one-time migration / conversion
/// - migration completion flags per company
class LocalStore {
  LocalStore(this._prefs);

  static const customersKey = 'revizio_customers';
  static const revisionsKey = 'revizio_revisions';
  static const trackedServicesKey = 'revizio_tracked_services';
  static const inspectionsKey = 'revizio_service_inspections';
  static const locationsKey = 'revizio_locations';
  static const cloudMigrationPrefix = 'revizio_cloud_migrated_v1_';
  static const localDefaultLocationId = 'loc-default';

  final SharedPreferences _prefs;

  static Future<LocalStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStore(prefs);
  }

  bool get hasPersistedBusinessData =>
      _prefs.containsKey(customersKey) ||
      _prefs.containsKey(revisionsKey) ||
      _prefs.containsKey(trackedServicesKey) ||
      _prefs.containsKey(inspectionsKey) ||
      _prefs.containsKey(locationsKey);

  bool get hasTrackedWorkflowData =>
      _prefs.containsKey(trackedServicesKey) ||
      _prefs.containsKey(inspectionsKey);

  bool isCloudMigrationDone(String companyId) {
    return _prefs.getBool('$cloudMigrationPrefix$companyId') ?? false;
  }

  Future<void> markCloudMigrationDone(String companyId) {
    return _prefs.setBool('$cloudMigrationPrefix$companyId', true);
  }

  List<Customer> loadCustomersRaw() {
    final raw = _prefs.getString(customersKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Customer.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<ServiceRevision> loadRevisionsRaw() {
    final raw = _prefs.getString(revisionsKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ServiceRevision.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<TrackedService> loadTrackedServicesRaw() {
    final raw = _prefs.getString(trackedServicesKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => TrackedService.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<ServiceInspection> loadInspectionsRaw() {
    final raw = _prefs.getString(inspectionsKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ServiceInspection.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  List<CompanyLocation> loadLocationsRaw() {
    final raw = _prefs.getString(locationsKey);
    if (raw == null) return const [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => CompanyLocation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static CompanyLocation defaultLocalLocation() {
    return const CompanyLocation(
      id: localDefaultLocationId,
      companyId: 'local',
      name: 'Locație principală',
      isDefault: true,
    );
  }

  List<CompanyLocation> loadLocations() {
    if (!_prefs.containsKey(locationsKey)) {
      return [defaultLocalLocation()];
    }
    final items = loadLocationsRaw();
    if (items.isEmpty) return [defaultLocalLocation()];
    return items;
  }

  List<Customer> loadCustomers() {
    if (!_prefs.containsKey(customersKey)) {
      return List<Customer>.from(MockData.customers);
    }
    return loadCustomersRaw();
  }

  List<TrackedService> loadTrackedServices() {
    if (hasTrackedWorkflowData) {
      return loadTrackedServicesRaw();
    }
    final legacy = loadRevisions();
    return LegacyRevisionConverter.fromRevisions(legacy).services;
  }

  List<ServiceInspection> loadInspections() {
    if (hasTrackedWorkflowData) {
      return loadInspectionsRaw();
    }
    final legacy = loadRevisions();
    return LegacyRevisionConverter.fromRevisions(legacy).inspections;
  }

  /// Legacy revisions (for cloud migration of old prefs). Prefer tracked flow.
  List<ServiceRevision> loadRevisions() {
    if (!_prefs.containsKey(revisionsKey)) {
      return List<ServiceRevision>.from(MockData.revisions);
    }
    return loadRevisionsRaw();
  }

  /// Seeds mock data once for **local-only** development (no Supabase).
  Future<
      ({
        List<Customer> customers,
        List<TrackedService> trackedServices,
        List<ServiceInspection> inspections,
      })> loadOrSeed() async {
    if (!hasPersistedBusinessData) {
      final customers = List<Customer>.from(MockData.customers);
      final converted =
          LegacyRevisionConverter.fromRevisions(MockData.revisions);
      final defaultLoc = defaultLocalLocation();
      final services = [
        for (final s in converted.services)
          s.copyWith(
            locationId: defaultLoc.id,
            locationName: defaultLoc.name,
          ),
      ];
      await saveWorkflow(
        customers: customers,
        trackedServices: services,
        inspections: converted.inspections,
        locations: [defaultLoc],
      );
      // Keep legacy key for any tooling that still reads revisions.
      await saveRevisions(MockData.revisions);
      return (
        customers: customers,
        trackedServices: services,
        inspections: converted.inspections,
      );
    }

    if (!hasTrackedWorkflowData && _prefs.containsKey(revisionsKey)) {
      final customers = loadCustomersRaw();
      final converted =
          LegacyRevisionConverter.fromRevisions(loadRevisionsRaw());
      final locations = loadLocations();
      final defaultLoc = locations.firstWhere(
        (l) => l.isDefault,
        orElse: () => locations.first,
      );
      final services = [
        for (final s in converted.services)
          s.locationId == null
              ? s.copyWith(
                  locationId: defaultLoc.id,
                  locationName: defaultLoc.name,
                )
              : s,
      ];
      await saveWorkflow(
        customers: customers,
        trackedServices: services,
        inspections: converted.inspections,
        locations: locations,
      );
      return (
        customers: customers,
        trackedServices: services,
        inspections: converted.inspections,
      );
    }

    if (!_prefs.containsKey(locationsKey)) {
      await saveLocations([defaultLocalLocation()]);
    }

    return (
      customers: loadCustomersRaw(),
      trackedServices: loadTrackedServicesRaw(),
      inspections: loadInspectionsRaw(),
    );
  }

  Future<void> saveWorkflow({
    required List<Customer> customers,
    required List<TrackedService> trackedServices,
    required List<ServiceInspection> inspections,
    List<CompanyLocation>? locations,
  }) async {
    await Future.wait([
      saveCustomers(customers),
      saveTrackedServices(trackedServices),
      saveInspections(inspections),
      if (locations != null) saveLocations(locations),
    ]);
  }

  Future<void> saveLocations(List<CompanyLocation> locations) async {
    final encoded = jsonEncode(locations.map((l) => l.toJson()).toList());
    await _prefs.setString(locationsKey, encoded);
  }

  Future<void> saveCustomers(List<Customer> customers) async {
    final encoded = jsonEncode(customers.map((c) => c.toJson()).toList());
    await _prefs.setString(customersKey, encoded);
  }

  Future<void> saveTrackedServices(List<TrackedService> services) async {
    final encoded = jsonEncode(services.map((s) => s.toJson()).toList());
    await _prefs.setString(trackedServicesKey, encoded);
  }

  Future<void> saveInspections(List<ServiceInspection> inspections) async {
    final encoded = jsonEncode(inspections.map((i) => i.toJson()).toList());
    await _prefs.setString(inspectionsKey, encoded);
  }

  Future<void> saveRevisions(List<ServiceRevision> revisions) async {
    final encoded = jsonEncode(revisions.map((r) => r.toJson()).toList());
    await _prefs.setString(revisionsKey, encoded);
  }

  @Deprecated('Use saveWorkflow')
  Future<void> saveAll({
    required List<Customer> customers,
    required List<ServiceRevision> revisions,
  }) async {
    final converted = LegacyRevisionConverter.fromRevisions(revisions);
    await saveWorkflow(
      customers: customers,
      trackedServices: converted.services,
      inspections: converted.inspections,
    );
    await saveRevisions(revisions);
  }
}
