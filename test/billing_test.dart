import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/billing/company_entitlements.dart';
import 'package:revizio/models/billing.dart';

void main() {
  group('CompanyEntitlements', () {
    test('fromJson reads snake_case keys', () {
      final e = CompanyEntitlements.fromJson({
        'can_use_marketplace': true,
        'can_use_contracts': false,
        'can_use_provider_profile': true,
        'max_locations': 5,
        'max_tracked_services': 50,
        'max_users': 3,
      });
      expect(e.canUseMarketplace, isTrue);
      expect(e.canUseContracts, isFalse);
      expect(e.maxLocations, 5);
      expect(e.formatLimit(-1), 'Nelimitat');
      expect(e.withinLimit(used: 4, limit: 5), isTrue);
      expect(e.withinLimit(used: 5, limit: 5), isFalse);
      expect(e.withinLimit(used: 100, limit: -1), isTrue);
    });

    test('local demo is safe without marketplace/contracts', () {
      expect(CompanyEntitlements.localDemo.canUseMarketplace, isFalse);
      expect(CompanyEntitlements.localDemo.canUseContracts, isFalse);
      expect(CompanyEntitlements.localDemo.maxLocations, -1);
    });

    test('freeDefault fails closed for paid gates', () {
      expect(CompanyEntitlements.freeDefault.canUseMarketplace, isFalse);
      expect(CompanyEntitlements.freeDefault.canUseContracts, isFalse);
      expect(CompanyEntitlements.freeDefault.maxLocations, 5);
    });

    test('fullAccess grandfather entitlements', () {
      expect(CompanyEntitlements.fullAccess.canUseMarketplace, isTrue);
      expect(CompanyEntitlements.fullAccess.canUseContracts, isTrue);
      expect(CompanyEntitlements.fullAccess.maxTrackedServices, -1);
    });
  });

  group('BillingPlan / CompanySubscription serialization', () {
    test('plan round-trip', () {
      final plan = BillingPlan.fromJson({
        'id': 'p1',
        'code': 'free',
        'name': 'Free',
        'description': 'Core',
        'is_public': true,
        'sort_order': 10,
        'entitlements': {
          'can_use_marketplace': false,
          'can_use_contracts': false,
          'max_locations': 5,
          'max_tracked_services': 50,
          'max_users': 3,
        },
      });
      expect(plan.code, 'free');
      expect(plan.entitlements.canUseMarketplace, isFalse);
      expect(plan.toJson()['code'], 'free');
    });

    test('subscription with nested plan + expired clears access', () {
      final active = CompanySubscription.fromJson({
        'id': 's1',
        'company_id': 'c1',
        'plan_id': 'p1',
        'status': 'active',
        'billing_provider': 'manual',
        'billing_plans': {
          'id': 'p1',
          'code': 'pro',
          'name': 'Pro',
          'entitlements': {
            'can_use_marketplace': true,
            'can_use_contracts': true,
            'max_locations': 50,
            'max_tracked_services': 1000,
            'max_users': 15,
          },
        },
      });
      expect(active.status, SubscriptionStatus.active);
      expect(active.entitlements.canUseMarketplace, isTrue);

      final expired = CompanySubscription.fromJson({
        'id': 's2',
        'company_id': 'c1',
        'plan_id': 'p1',
        'status': 'expired',
        'billing_provider': 'manual',
        'billing_plans': {
          'id': 'p1',
          'code': 'pro',
          'name': 'Pro',
          'entitlements': {
            'can_use_marketplace': true,
            'can_use_contracts': true,
            'max_locations': 50,
            'max_tracked_services': 1000,
            'max_users': 15,
          },
        },
      });
      expect(expired.status.grantsAccess, isFalse);
      expect(expired.entitlements.canUseMarketplace, isFalse);
      expect(expired.entitlements.canUseContracts, isFalse);
    });

    test('cancelled and past_due do not grant access', () {
      expect(SubscriptionStatus.cancelled.grantsAccess, isFalse);
      expect(SubscriptionStatus.pastDue.grantsAccess, isFalse);
      expect(SubscriptionStatus.trial.grantsAccess, isTrue);
    });

    test('usage counts fromJson', () {
      final u = CompanyUsageCounts.fromJson({
        'locations': 2,
        'tracked_services': 7,
        'users': 1,
      });
      expect(u.locations, 2);
      expect(u.trackedServices, 7);
      expect(u.users, 1);
    });
  });

  group('Billing provider abstraction', () {
    test('manual is default provider kind', () {
      expect(
        BillingProviderKind.fromDb(null),
        BillingProviderKind.manual,
      );
      expect(BillingProviderKind.manual.dbValue, 'manual');
      expect(BillingProviderKind.lemonsqueezy.dbValue, 'lemonsqueezy');
    });
  });

  group('M10 product policy', () {
    test('free plan shape gates advanced features', () {
      final free = CompanyEntitlements.fromJson({
        'can_use_marketplace': false,
        'can_use_contracts': false,
        'can_use_provider_profile': true,
        'max_locations': 5,
        'max_tracked_services': 50,
        'max_users': 3,
      });
      expect(free.canUseMarketplace, isFalse);
      expect(free.canUseContracts, isFalse);
      expect(free.canUseProviderProfile, isTrue);
    });

    test('legacy grandfather plan is full access', () {
      final legacy = CompanyEntitlements.fromJson({
        'can_use_marketplace': true,
        'can_use_contracts': true,
        'can_use_provider_profile': true,
        'max_locations': -1,
        'max_tracked_services': -1,
        'max_users': -1,
      });
      expect(legacy.canUseMarketplace, isTrue);
      expect(legacy.maxLocations < 0, isTrue);
    });
  });
}
