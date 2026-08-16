import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/provider_identity/provider_publish_readiness.dart';
import 'package:revizio/models/provider_coverage_area.dart';
import 'package:revizio/models/provider_profile.dart';
import 'package:revizio/models/provider_service_offering.dart';

void main() {
  group('ProviderPricingMode', () {
    test('quote does not require amount', () {
      expect(ProviderPricingMode.quote.isValidPrice(null), isTrue);
      expect(ProviderPricingMode.quote.isValidPrice(10), isTrue);
    });

    test('fixed/from require non-negative amount', () {
      expect(ProviderPricingMode.fixed.isValidPrice(null), isFalse);
      expect(ProviderPricingMode.fixed.isValidPrice(-1), isFalse);
      expect(ProviderPricingMode.fixed.isValidPrice(0), isTrue);
      expect(ProviderPricingMode.from.isValidPrice(99.5), isTrue);
    });

    test('fromDb maps values', () {
      expect(ProviderPricingMode.fromDb('fixed'), ProviderPricingMode.fixed);
      expect(ProviderPricingMode.fromDb('from'), ProviderPricingMode.from);
      expect(ProviderPricingMode.fromDb('quote'), ProviderPricingMode.quote);
      expect(ProviderPricingMode.fromDb(null), ProviderPricingMode.quote);
    });
  });

  group('publish readiness', () {
    test('ready when provider + name + active service', () {
      final r = evaluateProviderPublishReadiness(
        companyIsProvider: true,
        companyName: 'Acme SRL',
        displayName: '',
        activeOfferedServices: 1,
      );
      expect(r.canPublish, isTrue);
      expect(r.reasons, isEmpty);
    });

    test('blocks beneficiary-only company', () {
      final r = evaluateProviderPublishReadiness(
        companyIsProvider: false,
        companyName: 'Beneficiar SA',
        displayName: 'Beneficiar',
        activeOfferedServices: 2,
      );
      expect(r.canPublish, isFalse);
      expect(r.reasons, isNotEmpty);
    });

    test('blocks empty name and empty catalog', () {
      final r = evaluateProviderPublishReadiness(
        companyIsProvider: true,
        companyName: '  ',
        displayName: '',
        activeOfferedServices: 0,
      );
      expect(r.canPublish, isFalse);
      expect(r.reasons.length, greaterThanOrEqualTo(2));
    });
  });

  group('serialization', () {
    test('ProviderProfile snake_case round-trip fields', () {
      final profile = ProviderProfile.fromJson({
        'id': 'pp1',
        'company_id': 'co1',
        'display_name': 'Revizio Service',
        'description': 'Instalații',
        'phone': '0700',
        'email': 'a@b.c',
        'website': 'https://example.com',
        'coverage_summary': 'București',
        'is_published': true,
      });
      expect(profile.displayName, 'Revizio Service');
      expect(profile.isPublished, isTrue);
      expect(profile.resolvedDisplayName('Fallback'), 'Revizio Service');
      expect(
        ProviderProfile(id: 'x', companyId: 'c').resolvedDisplayName('Firma'),
        'Firma',
      );
      final json = profile.toSupabaseJson(includeId: true);
      expect(json['company_id'], 'co1');
      expect(json['is_published'], isTrue);
      expect(json['coverage_summary'], 'București');
    });

    test('ProviderServiceOffering pricing payload', () {
      final service = ProviderServiceOffering.fromJson({
        'id': 'ps1',
        'company_id': 'co1',
        'provider_profile_id': 'pp1',
        'service_type_id': 'st1',
        'title': 'PRAM',
        'description': 'Măsurători',
        'active': true,
        'pricing_mode': 'from',
        'price_amount': 150.5,
        'currency': 'RON',
      });
      expect(service.pricingMode, ProviderPricingMode.from);
      expect(service.priceAmount, 150.5);
      expect(service.serviceTypeId, 'st1');
      final payload = service.toSupabaseJson();
      expect(payload['pricing_mode'], 'from');
      expect(payload['price_amount'], 150.5);
      expect(payload['company_id'], 'co1');
    });

    test('ProviderCoverageArea label', () {
      final area = ProviderCoverageArea.fromJson({
        'id': 'pc1',
        'company_id': 'co1',
        'provider_profile_id': 'pp1',
        'city': 'Cluj-Napoca',
        'county': 'Cluj',
        'notes': '',
      });
      expect(area.label, 'Cluj-Napoca, Cluj');
      expect(area.toSupabaseJson()['county'], 'Cluj');
    });
  });

  group('isolation contract', () {
    test('supabase payloads always include owning company_id', () {
      const profile = ProviderProfile(id: 'p', companyId: 'tenant-a');
      const service = ProviderServiceOffering(
        id: 's',
        companyId: 'tenant-a',
        providerProfileId: 'p',
        title: 'Extinctoare',
      );
      const coverage = ProviderCoverageArea(
        id: 'c',
        companyId: 'tenant-a',
        providerProfileId: 'p',
        city: 'Iași',
      );
      expect(profile.toSupabaseJson()['company_id'], 'tenant-a');
      expect(service.toSupabaseJson()['company_id'], 'tenant-a');
      expect(coverage.toSupabaseJson()['company_id'], 'tenant-a');
      expect(service.toSupabaseJson()['company_id'], isNot('tenant-b'));
    });
  });
}
