import '../core/trust/provider_trust.dart';
import 'json_readers.dart';

enum ProviderVerificationStatus {
  unverified,
  pending,
  verified,
  rejected;

  String get dbValue => name;

  String get labelRo {
    switch (this) {
      case ProviderVerificationStatus.unverified:
        return 'Neverificat';
      case ProviderVerificationStatus.pending:
        return 'În verificare';
      case ProviderVerificationStatus.verified:
        return 'Verificat Revizio';
      case ProviderVerificationStatus.rejected:
        return 'Respins';
    }
  }

  /// Visible marketplace badge only when truly verified by admin.
  bool get showsVerifiedBadge => this == ProviderVerificationStatus.verified;

  static ProviderVerificationStatus fromDb(String? raw) {
    switch (raw) {
      case 'pending':
        return ProviderVerificationStatus.pending;
      case 'verified':
        return ProviderVerificationStatus.verified;
      case 'rejected':
        return ProviderVerificationStatus.rejected;
      case 'unverified':
      default:
        return ProviderVerificationStatus.unverified;
    }
  }
}

class ProviderReview {
  const ProviderReview({
    required this.id,
    required this.serviceRequestId,
    required this.beneficiaryCompanyId,
    required this.providerCompanyId,
    required this.overallRating,
    this.commentText = '',
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String serviceRequestId;
  final String beneficiaryCompanyId;
  final String providerCompanyId;
  final int overallRating;
  final String commentText;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ProviderReview.fromJson(Map<String, dynamic> json) {
    return ProviderReview(
      id: requireString(json, const ['id']),
      serviceRequestId: requireString(
        json,
        const ['serviceRequestId', 'service_request_id'],
      ),
      beneficiaryCompanyId: requireString(
        json,
        const ['beneficiaryCompanyId', 'beneficiary_company_id'],
      ),
      providerCompanyId: requireString(
        json,
        const ['providerCompanyId', 'provider_company_id'],
      ),
      overallRating: readInt(json, const ['overallRating', 'overall_rating']) ?? 0,
      commentText: readString(json, const ['commentText', 'comment_text']) ?? '',
      createdBy: readString(json, const ['createdBy', 'created_by']),
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'service_request_id': serviceRequestId,
        'beneficiary_company_id': beneficiaryCompanyId,
        'provider_company_id': providerCompanyId,
        'overall_rating': overallRating,
        'comment_text': commentText,
      };
}

/// Marketplace-safe public review row (no party company ids).
class ProviderPublicReview {
  const ProviderPublicReview({
    required this.id,
    required this.overallRating,
    this.commentText = '',
    this.createdAt,
  });

  final String id;
  final int overallRating;
  final String commentText;
  final DateTime? createdAt;

  factory ProviderPublicReview.fromJson(Map<String, dynamic> json) {
    return ProviderPublicReview(
      id: requireString(json, const ['id']),
      overallRating: readInt(json, const ['overallRating', 'overall_rating']) ?? 0,
      commentText: readString(json, const ['commentText', 'comment_text']) ?? '',
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
    );
  }
}

class ProviderTrustAggregate {
  const ProviderTrustAggregate({
    required this.providerCompanyId,
    required this.reviewCount,
    this.averageRating,
  });

  final String providerCompanyId;
  final int reviewCount;
  final double? averageRating;

  bool get hasReviews => reviewCount > 0 && averageRating != null;

  String get summaryLabel => trustSummaryLabel(
        reviewCount: reviewCount,
        averageRating: averageRating,
      );

  factory ProviderTrustAggregate.fromJson(Map<String, dynamic> json) {
    final avg = readNum(json, const ['averageRating', 'average_rating']);
    return ProviderTrustAggregate(
      providerCompanyId: requireString(
        json,
        const ['providerCompanyId', 'provider_company_id', 'company_id'],
      ),
      reviewCount: readInt(json, const ['reviewCount', 'review_count']) ?? 0,
      averageRating: avg?.toDouble(),
    );
  }

  factory ProviderTrustAggregate.empty(String providerCompanyId) {
    return ProviderTrustAggregate(
      providerCompanyId: providerCompanyId,
      reviewCount: 0,
    );
  }
}

class ProviderCertification {
  const ProviderCertification({
    required this.id,
    required this.providerCompanyId,
    required this.title,
    this.issuer = '',
    this.identifier = '',
    this.issuedOn,
    this.expiresOn,
    this.status = 'claimed',
    this.notes = '',
  });

  final String id;
  final String providerCompanyId;
  final String title;
  final String issuer;
  final String identifier;
  final DateTime? issuedOn;
  final DateTime? expiresOn;
  final String status;
  final String notes;

  factory ProviderCertification.fromJson(Map<String, dynamic> json) {
    return ProviderCertification(
      id: requireString(json, const ['id']),
      providerCompanyId: requireString(
        json,
        const ['providerCompanyId', 'provider_company_id'],
      ),
      title: requireString(json, const ['title']),
      issuer: readString(json, const ['issuer']) ?? '',
      identifier: readString(json, const ['identifier']) ?? '',
      issuedOn: readDateTime(json, const ['issuedOn', 'issued_on']),
      expiresOn: readDateTime(json, const ['expiresOn', 'expires_on']),
      status: readString(json, const ['status']) ?? 'claimed',
      notes: readString(json, const ['notes']) ?? '',
    );
  }

  Map<String, dynamic> toSupabaseInsertJson() => {
        'provider_company_id': providerCompanyId,
        'title': title,
        'issuer': issuer,
        'identifier': identifier,
        'issued_on': issuedOn?.toIso8601String().split('T').first,
        'expires_on': expiresOn?.toIso8601String().split('T').first,
        'status': status,
        'notes': notes,
      };
}

ProviderReview? reviewForRequest({
  required Iterable<ProviderReview> reviews,
  required String serviceRequestId,
}) {
  for (final r in reviews) {
    if (r.serviceRequestId == serviceRequestId) return r;
  }
  return null;
}
