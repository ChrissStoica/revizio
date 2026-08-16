import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:revizio/data/local_store.dart';
import 'package:revizio/models/customer.dart';
import 'package:revizio/models/inspection_operational_status.dart';
import 'package:revizio/models/service_inspection.dart';
import 'package:revizio/models/tracked_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocalStore cloud migration flags', () {
    test('marks migration done per company idempotently', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await LocalStore.create();
      const companyId = 'company-a';

      expect(store.isCloudMigrationDone(companyId), isFalse);
      await store.markCloudMigrationDone(companyId);
      expect(store.isCloudMigrationDone(companyId), isTrue);
      expect(store.isCloudMigrationDone('company-b'), isFalse);
    });

    test('detects persisted workflow data without mock fallback', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await LocalStore.create();
      expect(store.hasPersistedBusinessData, isFalse);
      expect(store.loadCustomersRaw(), isEmpty);

      await store.saveWorkflow(
        customers: const [
          Customer(
            id: 'c1',
            companyName: 'Acme',
            contactName: 'Ana',
            phone: '1',
            email: 'a@a.ro',
            address: 'Str',
            city: 'Sibiu',
          ),
        ],
        trackedServices: const [
          TrackedService(
            id: 'ts1',
            customerId: 'c1',
            title: 'Serviciu',
            location: 'Sibiu',
            recurrenceMonths: 12,
            serviceTypeName: 'Tip',
          ),
        ],
        inspections: [
          ServiceInspection(
            id: 'i1',
            trackedServiceId: 'ts1',
            dueDate: DateTime(2026, 8, 1),
            status: InspectionOperationalStatus.toContact,
          ),
        ],
      );

      expect(store.hasPersistedBusinessData, isTrue);
      expect(store.loadCustomersRaw(), hasLength(1));
      expect(store.loadTrackedServicesRaw(), hasLength(1));
      expect(store.loadInspectionsRaw(), hasLength(1));
    });
  });
}
