import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/trust/provider_trust.dart';
import 'package:revizio/models/provider_review.dart';

void main() {
  group('review eligibility', () {
    test('completed request is eligible for beneficiary', () {
      expect(
        isServiceRequestReviewEligible(
          requestStatus: 'completed',
          beneficiaryCompanyId: 'ben',
          providerCompanyId: 'prov',
          callerCompanyId: 'ben',
          hasExistingReview: false,
        ),
        isTrue,
      );
    });

    test('non-completed cannot be reviewed', () {
      for (final status in ['sent', 'accepted', 'rejected', 'cancelled']) {
        expect(
          isServiceRequestReviewEligible(
            requestStatus: status,
            beneficiaryCompanyId: 'ben',
            providerCompanyId: 'prov',
            callerCompanyId: 'ben',
            hasExistingReview: false,
          ),
          isFalse,
          reason: status,
        );
      }
    });

    test('one review per request — existing blocks', () {
      expect(
        isServiceRequestReviewEligible(
          requestStatus: 'completed',
          beneficiaryCompanyId: 'ben',
          providerCompanyId: 'prov',
          callerCompanyId: 'ben',
          hasExistingReview: true,
        ),
        isFalse,
      );
    });

    test('provider / self cannot create review', () {
      expect(
        isServiceRequestReviewEligible(
          requestStatus: 'completed',
          beneficiaryCompanyId: 'ben',
          providerCompanyId: 'prov',
          callerCompanyId: 'prov',
          hasExistingReview: false,
        ),
        isFalse,
      );
      expect(
        isServiceRequestReviewEligible(
          requestStatus: 'completed',
          beneficiaryCompanyId: 'same',
          providerCompanyId: 'same',
          callerCompanyId: 'same',
          hasExistingReview: false,
        ),
        isFalse,
      );
    });

    test('third company cannot review', () {
      expect(
        isServiceRequestReviewEligible(
          requestStatus: 'completed',
          beneficiaryCompanyId: 'ben',
          providerCompanyId: 'prov',
          callerCompanyId: 'other',
          hasExistingReview: false,
        ),
        isFalse,
      );
    });
  });

  group('rating validation / aggregates', () {
    test('invalid ratings rejected', () {
      expect(isValidOverallRating(0), isFalse);
      expect(isValidOverallRating(6), isFalse);
      expect(isValidOverallRating(3), isTrue);
    });

    test('average and count are correct; zero does not fake', () {
      expect(averageRating(const []), isNull);
      expect(averageRating(const [5, 4, 3]), 4.0);
      expect(
        trustSummaryLabel(reviewCount: 0, averageRating: null),
        'Fără evaluări încă',
      );
      expect(
        trustSummaryLabel(reviewCount: 2, averageRating: 4.5),
        '4.50 · 2 evaluări',
      );
    });

    test('comment sanitize truncates', () {
      final long = 'a' * 2500;
      expect(sanitizeReviewComment(long).length, 2000);
    });
  });

  group('ProviderReview model', () {
    test('serialization uses two party ids', () {
      final review = ProviderReview.fromJson({
        'id': 'r1',
        'service_request_id': 'sr1',
        'beneficiary_company_id': 'ben',
        'provider_company_id': 'prov',
        'overall_rating': 5,
        'comment_text': 'Bun',
      });
      expect(review.beneficiaryCompanyId, 'ben');
      expect(review.toJson().containsKey('company_id'), isFalse);
    });
  });

  group('verification authority', () {
    test('verified badge only for verified status', () {
      expect(ProviderVerificationStatus.unverified.showsVerifiedBadge, isFalse);
      expect(ProviderVerificationStatus.pending.showsVerifiedBadge, isFalse);
      expect(ProviderVerificationStatus.verified.showsVerifiedBadge, isTrue);
      expect(ProviderVerificationStatus.rejected.showsVerifiedBadge, isFalse);
    });
  });

  group('reviewForRequest', () {
    test('finds review for request id', () {
      const review = ProviderReview(
        id: '1',
        serviceRequestId: 'sr',
        beneficiaryCompanyId: 'b',
        providerCompanyId: 'p',
        overallRating: 4,
      );
      expect(
        reviewForRequest(reviews: [review], serviceRequestId: 'sr')?.id,
        '1',
      );
      expect(
        reviewForRequest(reviews: [review], serviceRequestId: 'other'),
        isNull,
      );
    });
  });
}
