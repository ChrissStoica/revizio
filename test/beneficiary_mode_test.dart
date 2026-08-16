import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:revizio/core/utils/date_math.dart';
import 'package:revizio/data/local_store.dart';
import 'package:revizio/models/inspection_operational_status.dart';
import 'package:revizio/models/service_inspection.dart';
import 'package:revizio/models/tracked_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('beneficiary tracked service', () {
    test('JSON round-trip with null customerId', () {
      const service = TrackedService(
        id: 'ts-own',
        title: 'PRAM sediu',
        location: 'Parter',
        locationId: 'loc-1',
        locationName: 'Sibiu',
        recurrenceMonths: 12,
      );
      expect(service.isOwnObligation, isTrue);
      final again = TrackedService.fromJson(service.toJson());
      expect(again.customerId, isNull);
      expect(again.locationId, 'loc-1');
      expect(again.toSupabaseJson()['customer_id'], isNull);
      expect(
        trackedServiceDetailPath(again),
        '/locations/loc-1/services/ts-own',
      );
    });

    test('local complete without customer creates next due', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await LocalStore.create();
      final locations = store.loadLocations();
      final loc = locations.first;

      final service = TrackedService(
        id: 'ts1',
        title: 'Împământare',
        location: 'Depozit',
        locationId: loc.id,
        locationName: loc.name,
        recurrenceMonths: 12,
      );
      final open = ServiceInspection(
        id: 'i1',
        trackedServiceId: 'ts1',
        dueDate: DateTime(2026, 8, 1),
        status: InspectionOperationalStatus.scheduled,
      );

      final completedOn = DateTime(2026, 8, 12);
      final completed = open.copyWith(
        status: InspectionOperationalStatus.completed,
        completedDate: dateOnly(completedOn),
      );
      final next = ServiceInspection(
        id: 'i2',
        trackedServiceId: service.id,
        dueDate: addCalendarMonths(dateOnly(completedOn), 12),
        status: InspectionOperationalStatus.toContact,
      );

      await store.saveWorkflow(
        customers: const [],
        trackedServices: [service],
        inspections: [completed, next],
        locations: locations,
      );

      final loaded = store.loadTrackedServicesRaw();
      expect(loaded.single.customerId, isNull);
      expect(loaded.single.locationId, loc.id);
      final insp = store.loadInspectionsRaw();
      expect(insp.where((i) => i.status.isOpen), hasLength(1));
      expect(insp.firstWhere((i) => i.status.isOpen).dueDate, DateTime(2027, 8, 12));
    });
  });
}
