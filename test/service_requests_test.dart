import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/service_requests/service_request_status.dart';
import 'package:revizio/models/service_request.dart';

void main() {
  group('ServiceRequestStatus machine', () {
    test('provider can accept sent', () {
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.accepted,
          actor: ServiceRequestActor.provider,
        ),
        isTrue,
      );
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.accepted,
          actor: ServiceRequestActor.beneficiary,
        ),
        isFalse,
      );
    });

    test('beneficiary accepts proposed reschedule; provider cannot', () {
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.rescheduleProposed,
          to: ServiceRequestStatus.accepted,
          actor: ServiceRequestActor.beneficiary,
        ),
        isTrue,
      );
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.rescheduleProposed,
          to: ServiceRequestStatus.accepted,
          actor: ServiceRequestActor.provider,
        ),
        isFalse,
      );
    });

    test('provider reject / propose; beneficiary cancel', () {
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.rejected,
          actor: ServiceRequestActor.provider,
        ),
        isTrue,
      );
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.rescheduleProposed,
          actor: ServiceRequestActor.provider,
        ),
        isTrue,
      );
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.cancelled,
          actor: ServiceRequestActor.beneficiary,
        ),
        isTrue,
      );
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.cancelled,
          actor: ServiceRequestActor.provider,
        ),
        isFalse,
      );
    });

    test('completed only from accepted', () {
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.accepted,
          to: ServiceRequestStatus.completed,
          actor: ServiceRequestActor.provider,
        ),
        isTrue,
      );
      expect(
        canTransitionServiceRequest(
          from: ServiceRequestStatus.sent,
          to: ServiceRequestStatus.completed,
          actor: ServiceRequestActor.provider,
        ),
        isFalse,
      );
    });
  });

  group('ServiceRequest model', () {
    test('serialization uses two party company ids', () {
      final req = ServiceRequest.fromJson({
        'id': 'r1',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'tracked_service_id': 'ts',
        'service_inspection_id': 'si',
        'status': 'sent',
        'requested_at': '2026-08-20T09:00:00Z',
        'beneficiary_message': 'Va rog',
        'service_title': 'PRAM',
      });
      expect(req.beneficiaryCompanyId, 'ben');
      expect(req.providerCompanyId, 'prov');
      expect(req.status, ServiceRequestStatus.sent);
      expect(req.serviceTitle, 'PRAM');
      final json = req.toJson();
      expect(json.containsKey('company_id'), isFalse);
      expect(json['beneficiary_company_id'], 'ben');
      expect(json['provider_company_id'], 'prov');
    });

    test('activeRequestFor finds active and ignores rejected', () {
      final active = ServiceRequest.fromJson({
        'id': 'a',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'tracked_service_id': 'ts',
        'service_inspection_id': 'si',
        'status': 'sent',
        'requested_at': '2026-08-20T09:00:00Z',
      });
      final rejected = ServiceRequest.fromJson({
        'id': 'b',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'tracked_service_id': 'ts',
        'service_inspection_id': 'si',
        'status': 'rejected',
        'requested_at': '2026-08-19T09:00:00Z',
      });
      expect(
        activeRequestFor(
          items: [rejected, active],
          inspectionId: 'si',
          providerCompanyId: 'prov',
        )?.id,
        'a',
      );
      expect(
        activeRequestFor(
          items: [rejected],
          inspectionId: 'si',
          providerCompanyId: 'prov',
        ),
        isNull,
      );
    });

    test('dbValue round-trip for reschedule_proposed', () {
      expect(
        ServiceRequestStatus.fromDb('reschedule_proposed'),
        ServiceRequestStatus.rescheduleProposed,
      );
      expect(
        ServiceRequestStatus.rescheduleProposed.dbValue,
        'reschedule_proposed',
      );
    });
  });
}
