import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:revizio/data/local_store.dart';
import 'package:revizio/models/customer.dart';
import 'package:revizio/models/service_revision.dart';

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

    test('detects persisted business data without mock fallback', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await LocalStore.create();
      expect(store.hasPersistedBusinessData, isFalse);
      expect(store.loadCustomersRaw(), isEmpty);

      await store.saveAll(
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
        revisions: [
          ServiceRevision(
            id: 'r1',
            customerId: 'c1',
            title: 'Rev',
            category: 'Tip',
            location: 'Sibiu',
            lastInspectionDate: DateTime(2026, 1, 1),
            nextInspectionDate: DateTime(2026, 8, 1),
            recurrenceMonths: 12,
          ),
        ],
      );

      expect(store.hasPersistedBusinessData, isTrue);
      expect(store.loadCustomersRaw(), hasLength(1));
      expect(store.loadRevisionsRaw(), hasLength(1));
    });
  });
}
