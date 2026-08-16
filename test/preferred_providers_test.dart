import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/models/preferred_provider.dart';

void main() {
  group('PreferredProvider serialization', () {
    test('snake_case round-trip core fields', () {
      final pref = PreferredProvider.fromJson({
        'id': 'pp1',
        'beneficiary_company_id': 'ben-1',
        'provider_company_id': 'prov-1',
        'beneficiary_service_type_id': 'st-ben',
        'location_id': 'loc-1',
        'active': true,
        'notes': '',
      });
      expect(pref.beneficiaryCompanyId, 'ben-1');
      expect(pref.providerCompanyId, 'prov-1');
      expect(pref.beneficiaryServiceTypeId, 'st-ben');
      expect(pref.locationId, 'loc-1');
      expect(pref.isLocationSpecific, isTrue);

      final insert = pref.toSupabaseInsertJson();
      expect(insert['beneficiary_company_id'], 'ben-1');
      expect(insert['provider_company_id'], 'prov-1');
      expect(insert.containsKey('company_id'), isFalse);
    });

    test('ProviderLinkCandidate from search RPC shape', () {
      final c = ProviderLinkCandidate.fromJson({
        'company_id': 'c1',
        'display_name': 'ElectroTest SRL',
        'city': 'Sibiu',
        'coverage_summary': 'Sibiu + Brașov',
        'cui': 'RO123',
      });
      expect(c.displayName, 'ElectroTest SRL');
      expect(c.cui, 'RO123');
    });
  });

  group('resolvePreferredProvider', () {
    const typeId = 'st-pram';
    final locationSpecific = PreferredProvider(
      id: '1',
      beneficiaryCompanyId: 'ben',
      providerCompanyId: 'prov-a',
      beneficiaryServiceTypeId: typeId,
      locationId: 'loc-sibiu',
      providerDisplayName: 'Provider A',
    );
    final companyWide = PreferredProvider(
      id: '2',
      beneficiaryCompanyId: 'ben',
      providerCompanyId: 'prov-b',
      beneficiaryServiceTypeId: typeId,
      locationId: null,
      providerDisplayName: 'Provider B',
    );
    final otherType = PreferredProvider(
      id: '3',
      beneficiaryCompanyId: 'ben',
      providerCompanyId: 'prov-c',
      beneficiaryServiceTypeId: 'st-other',
      locationId: 'loc-sibiu',
    );

    test('prefers location-specific over company-wide', () {
      final resolved = resolvePreferredProvider(
        items: [companyWide, locationSpecific, otherType],
        beneficiaryServiceTypeId: typeId,
        locationId: 'loc-sibiu',
      );
      expect(resolved?.providerCompanyId, 'prov-a');
    });

    test('falls back to company-wide when location has no row', () {
      final resolved = resolvePreferredProvider(
        items: [companyWide, otherType],
        beneficiaryServiceTypeId: typeId,
        locationId: 'loc-brasov',
      );
      expect(resolved?.providerCompanyId, 'prov-b');
    });

    test('returns null when no match', () {
      final resolved = resolvePreferredProvider(
        items: [otherType],
        beneficiaryServiceTypeId: typeId,
        locationId: 'loc-sibiu',
      );
      expect(resolved, isNull);
    });

    test('ignores inactive', () {
      final inactive = locationSpecific.copyWith(active: false);
      final resolved = resolvePreferredProvider(
        items: [inactive, companyWide],
        beneficiaryServiceTypeId: typeId,
        locationId: 'loc-sibiu',
      );
      expect(resolved?.providerCompanyId, 'prov-b');
    });
  });

  group('isolation / business rules (contracts)', () {
    test('insert payload never uses single company_id', () {
      const pref = PreferredProvider(
        id: 'x',
        beneficiaryCompanyId: 'tenant-a',
        providerCompanyId: 'tenant-b',
        beneficiaryServiceTypeId: 'st',
      );
      final json = pref.toSupabaseInsertJson();
      expect(json.keys, containsAll([
        'beneficiary_company_id',
        'provider_company_id',
        'beneficiary_service_type_id',
      ]));
      expect(json['beneficiary_company_id'], isNot(json['provider_company_id']));
    });

    test('service type is beneficiary-scoped field name', () {
      // Documents ADR: we never store provider_service_type_id.
      const pref = PreferredProvider(
        id: 'x',
        beneficiaryCompanyId: 'ben',
        providerCompanyId: 'prov',
        beneficiaryServiceTypeId: 'ben-local-type',
      );
      expect(
        pref.toSupabaseInsertJson().containsKey('service_type_id'),
        isFalse,
      );
      expect(
        pref.toSupabaseInsertJson()['beneficiary_service_type_id'],
        'ben-local-type',
      );
    });
  });
}
