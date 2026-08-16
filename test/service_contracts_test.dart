import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/contracts/service_contract_rules.dart';
import 'package:revizio/models/service_contract.dart';

void main() {
  group('contract date / renewal validation', () {
    test('valid and invalid date ranges', () {
      final start = DateTime(2026, 1, 1);
      expect(isValidContractDateRange(start, DateTime(2026, 12, 31)), isTrue);
      expect(isValidContractDateRange(start, start), isTrue);
      expect(isValidContractDateRange(start, null), isTrue);
      expect(isValidContractDateRange(start, DateTime(2025, 12, 31)), isFalse);
    });

    test('automatic renewal requires months', () {
      expect(
        isValidAutomaticRenewal(
          mode: ContractRenewalMode.automatic,
          renewalMonths: 12,
        ),
        isTrue,
      );
      expect(
        isValidAutomaticRenewal(
          mode: ContractRenewalMode.automatic,
          renewalMonths: null,
        ),
        isFalse,
      );
      expect(
        isValidAutomaticRenewal(
          mode: ContractRenewalMode.none,
          renewalMonths: null,
        ),
        isTrue,
      );
    });

    test('renewal display prefers end date', () {
      final hint = nextRenewalDisplayDate(
        mode: ContractRenewalMode.manual,
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2027, 8, 15),
      );
      expect(hint, DateTime(2027, 8, 15));
    });
  });

  group('lifecycle helper', () {
    final start = DateTime(2025, 1, 1);
    final today = DateTime(2026, 8, 16);

    test('terminated and draft win', () {
      expect(
        resolveContractLifecycle(
          status: ServiceContractStatus.terminated,
          startDate: start,
          endDate: DateTime(2027, 1, 1),
          today: today,
        ),
        ContractLifecycle.terminated,
      );
      expect(
        resolveContractLifecycle(
          status: ServiceContractStatus.draft,
          startDate: start,
          today: today,
        ),
        ContractLifecycle.draft,
      );
    });

    test('dates override stale active status when expired', () {
      expect(
        resolveContractLifecycle(
          status: ServiceContractStatus.active,
          startDate: start,
          endDate: DateTime(2026, 1, 1),
          today: today,
        ),
        ContractLifecycle.expired,
      );
    });

    test('expiring soon within 30 days', () {
      expect(
        resolveContractLifecycle(
          status: ServiceContractStatus.active,
          startDate: start,
          endDate: DateTime(2026, 8, 30),
          today: today,
        ),
        ContractLifecycle.expiringSoon,
      );
    });

    test('active when end far away', () {
      expect(
        resolveContractLifecycle(
          status: ServiceContractStatus.active,
          startDate: start,
          endDate: DateTime(2027, 8, 15),
          today: today,
        ),
        ContractLifecycle.active,
      );
    });
  });

  group('transition helpers', () {
    test('beneficiary update/activate/terminate rules', () {
      expect(canBeneficiaryUpdateContract(ServiceContractStatus.active), isTrue);
      expect(
        canBeneficiaryUpdateContract(ServiceContractStatus.terminated),
        isFalse,
      );
      expect(canBeneficiaryActivateContract(ServiceContractStatus.draft), isTrue);
      expect(
        canBeneficiaryActivateContract(ServiceContractStatus.active),
        isFalse,
      );
      expect(
        canBeneficiaryTerminateContract(ServiceContractStatus.expired),
        isTrue,
      );
    });
  });

  group('ServiceContract model', () {
    test('serialization uses two party ids and beneficiary service type', () {
      final c = ServiceContract.fromJson({
        'id': 'c1',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'beneficiary_service_type_id': 'st-ben',
        'location_id': 'loc1',
        'tracked_service_id': 'ts1',
        'title': 'PRAM 2026',
        'start_date': '2026-01-01',
        'end_date': '2026-12-31',
        'renewal_mode': 'manual',
        'status': 'active',
        'reference_code': 'CTR-1',
      });
      expect(c.beneficiaryCompanyId, 'ben');
      expect(c.providerCompanyId, 'prov');
      expect(c.beneficiaryServiceTypeId, 'st-ben');
      expect(c.toJson().containsKey('company_id'), isFalse);
      expect(c.lifecycle(today: DateTime(2026, 6, 1)), ContractLifecycle.active);
    });

    test('activeContractForTrackedService prefers active over draft', () {
      final draft = ServiceContract.fromJson({
        'id': 'd',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'tracked_service_id': 'ts',
        'title': 'Draft',
        'start_date': '2026-01-01',
        'status': 'draft',
        'renewal_mode': 'none',
      });
      final active = ServiceContract.fromJson({
        'id': 'a',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'tracked_service_id': 'ts',
        'title': 'Active',
        'start_date': '2026-01-01',
        'status': 'active',
        'renewal_mode': 'none',
      });
      expect(
        activeContractForTrackedService(
          items: [draft, active],
          trackedServiceId: 'ts',
        )?.id,
        'a',
      );
    });
  });
}
