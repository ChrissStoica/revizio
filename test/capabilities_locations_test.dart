import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:revizio/data/auth_repository.dart';
import 'package:revizio/data/local_store.dart';
import 'package:revizio/models/company.dart';
import 'package:revizio/models/location.dart';
import 'package:revizio/models/tracked_service.dart';

void main() {
  group('Company capabilities JSON', () {
    test('round-trip is_provider / is_beneficiary', () {
      const company = Company(
        id: 'c1',
        name: 'Acme',
        isProvider: true,
        isBeneficiary: true,
      );
      final again = Company.fromJson(company.toJson());
      expect(again.isProvider, isTrue);
      expect(again.isBeneficiary, isTrue);

      final fromSnake = Company.fromJson({
        'id': 'c2',
        'name': 'Beta',
        'is_provider': false,
        'is_beneficiary': true,
      });
      expect(fromSnake.isProvider, isFalse);
      expect(fromSnake.isBeneficiary, isTrue);
    });

    test('defaults provider true when missing', () {
      final company = Company.fromJson({'id': 'c3', 'name': 'Gamma'});
      expect(company.isProvider, isTrue);
      expect(company.isBeneficiary, isFalse);
    });
  });

  group('CompanyLocation JSON', () {
    test('round-trip', () {
      const loc = CompanyLocation(
        id: 'l1',
        companyId: 'c1',
        name: 'Sibiu',
        city: 'Sibiu',
        isDefault: true,
      );
      final again = CompanyLocation.fromJson(loc.toJson());
      expect(again.name, 'Sibiu');
      expect(again.isDefault, isTrue);
      expect(again.companyId, 'c1');
    });
  });

  group('TrackedService locationId', () {
    test('round-trip locationId and label helper', () {
      const service = TrackedService(
        id: 'ts1',
        customerId: 'cu1',
        title: 'PRAM',
        location: 'Depozit',
        locationId: 'loc-1',
        locationName: 'Sibiu',
        recurrenceMonths: 12,
      );
      final again = TrackedService.fromJson(service.toJson());
      expect(again.locationId, 'loc-1');
      expect(again.locationName, 'Sibiu');
      expect(
        trackedServiceLocationLabel(again),
        'Sibiu · Depozit',
      );
      expect(
        again.toSupabaseJson()['location_id'],
        'loc-1',
      );
    });

    test('resolves name from company locations list', () {
      const service = TrackedService(
        id: 'ts1',
        customerId: 'cu1',
        title: 'PRAM',
        location: 'Etaj 2',
        locationId: 'loc-1',
        recurrenceMonths: 12,
      );
      const locs = [
        CompanyLocation(
          id: 'loc-1',
          companyId: 'c1',
          name: 'Brașov',
          isDefault: true,
        ),
      ];
      expect(
        trackedServiceLocationLabel(service, companyLocations: locs),
        'Brașov · Etaj 2',
      );
    });
  });

  group('AuthRepository capabilities guard', () {
    test('rejects both flags false', () async {
      final repo = AuthRepository();
      expect(
        () => repo.updateCompanyCapabilities(
          isProvider: false,
          isBeneficiary: false,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('LocalStore locations', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('seeds default location and stores locationId on service', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await LocalStore.create();
      final seeded = await store.loadOrSeed();
      final locations = store.loadLocations();
      expect(locations, isNotEmpty);
      expect(locations.any((l) => l.isDefault), isTrue);

      final withLoc = seeded.trackedServices.first.copyWith(
        locationId: locations.first.id,
        locationName: locations.first.name,
      );
      await store.saveTrackedServices([withLoc]);
      final loaded = store.loadTrackedServicesRaw();
      expect(loaded.first.locationId, locations.first.id);
    });
  });
}
