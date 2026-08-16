import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/marketplace/marketplace_text.dart';
import 'package:revizio/models/marketplace_provider.dart';

void main() {
  group('normalizeMarketplaceText', () {
    test('folds Romanian diacritics', () {
      expect(normalizeMarketplaceText('București'), 'bucuresti');
      expect(normalizeMarketplaceText('PRĂM'), 'pram');
      expect(normalizeMarketplaceText('  Șibiu  '), 'sibiu');
    });
  });

  group('service matching (no tenant type IDs)', () {
    test('matches offering title text, not type ids', () {
      expect(
        marketplaceOfferingMatchesServiceNeed(
          offeringTitle: 'Verificare PRAM',
          serviceNeedQuery: 'pram',
        ),
        isTrue,
      );
      expect(
        marketplaceOfferingMatchesServiceNeed(
          offeringTitle: 'Extinctoare',
          offeringDescription: 'Verificare periodica',
          serviceNeedQuery: 'extinct',
        ),
        isTrue,
      );
      expect(
        marketplaceOfferingMatchesServiceNeed(
          offeringTitle: 'Extinctoare',
          serviceNeedQuery: 'pram',
        ),
        isFalse,
      );
    });

    test('empty service need matches any offering', () {
      expect(
        marketplaceOfferingMatchesServiceNeed(
          offeringTitle: 'Anything',
          serviceNeedQuery: '',
        ),
        isTrue,
      );
    });
  });

  group('MarketplaceEntryContext.wouldMatchLocally', () {
    test('unpublished or without offerings is not discoverable', () {
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: false,
          activeOfferings: 2,
          offeringTitle: 'PRAM',
        ),
        isFalse,
      );
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 0,
          offeringTitle: 'PRAM',
        ),
        isFalse,
      );
    });

    test('published with active offering is discoverable', () {
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 1,
          offeringTitle: 'Verificare PRAM',
          serviceNeed: 'pram',
        ),
        isTrue,
      );
    });

    test('city filter uses coverage / summary / company city', () {
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 1,
          offeringTitle: 'PRAM',
          cityFilter: 'Sibiu',
          coverageCity: 'Sibiu',
        ),
        isTrue,
      );
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 1,
          offeringTitle: 'PRAM',
          cityFilter: 'Brașov',
          coverageSummary: 'Zona Brașov',
        ),
        isTrue,
      );
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 1,
          offeringTitle: 'PRAM',
          cityFilter: 'Cluj',
          companyCity: 'Cluj-Napoca',
        ),
        isTrue,
      );
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 1,
          offeringTitle: 'PRAM',
          cityFilter: 'Iași',
          coverageCity: 'Sibiu',
        ),
        isFalse,
      );
    });

    test('empty city filter includes coverage-unspecified providers', () {
      expect(
        MarketplaceEntryContext.wouldMatchLocally(
          isProvider: true,
          isPublished: true,
          activeOfferings: 1,
          offeringTitle: 'PRAM',
          cityFilter: '',
        ),
        isTrue,
      );
    });
  });

  group('MarketplaceSearchHit serialization', () {
    test('parses RPC snake_case shape without private fields', () {
      final hit = MarketplaceSearchHit.fromJson({
        'company_id': 'prov-1',
        'display_name': 'ElectroTest SRL',
        'description': 'Public desc',
        'coverage_summary': 'Sibiu',
        'company_city': 'Sibiu',
        'matched_offering_id': 'off-1',
        'matched_offering_title': 'PRAM',
        'matched_offering_description': '',
        'matched_pricing_mode': 'from',
        'matched_price_amount': 150,
        'matched_currency': 'RON',
        'coverage_labels': 'Sibiu, Sibiu',
        'coverage_unspecified': false,
        'review_count': 0,
        'average_rating': null,
      });
      expect(hit.companyId, 'prov-1');
      expect(hit.displayName, 'ElectroTest SRL');
      expect(hit.pricingHint, 'De la 150 RON');
      expect(hit.trustHint, 'Fără evaluări încă');
      final json = hit.toJson();
      expect(json.containsKey('customers'), isFalse);
      expect(json.containsKey('notification_preferences'), isFalse);
      expect(json['matched_pricing_mode'], 'from');
      expect(json['review_count'], 0);
      expect(json['average_rating'], isNull);
    });
  });

  group('MarketplaceProviderDetail', () {
    test('parses offerings and coverage arrays', () {
      final detail = MarketplaceProviderDetail.fromJson({
        'company_id': 'p1',
        'display_name': 'Provider',
        'description': 'D',
        'phone': '0700',
        'email': 'a@b.c',
        'website': '',
        'coverage_summary': 'RO',
        'company_city': 'Sibiu',
        'is_published': true,
        'offerings': [
          {
            'id': 'o1',
            'title': 'PRAM',
            'description': '',
            'pricing_mode': 'quote',
            'price_amount': null,
            'currency': 'RON',
          },
        ],
        'coverage': [
          {'city': 'Sibiu', 'county': 'Sibiu', 'notes': ''},
        ],
      });
      expect(detail.offerings, hasLength(1));
      expect(detail.coverage.single.label, 'Sibiu, Sibiu');
      expect(detail.isPublished, isTrue);
    });
  });

  group('preferred vs marketplace separation', () {
    test('marketplace entry context does not imply preferred mutation fields', () {
      const entry = MarketplaceEntryContext(
        trackedServiceId: 'ts1',
        locationId: 'loc1',
        serviceTypeId: 'st1',
        serviceTitle: 'PRAM sediu',
        serviceTypeName: 'PRAM',
        locationCity: 'Sibiu',
      );
      expect(entry.serviceNeedQuery, 'PRAM');
      // Selection → ServiceRequest uses provider_company_id only; preferred
      // remains a separate M5 action (no auto-link fields here).
      expect(entry.trackedServiceId, 'ts1');
    });
  });
}
