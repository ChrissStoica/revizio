import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../core/trust/provider_trust.dart';
import '../models/provider_review.dart';

class ProviderTrustRepository {
  ProviderTrustRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<ProviderReview>> listMine() async {
    final rows = await _db
        .from('provider_reviews')
        .select()
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map(
          (e) => ProviderReview.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<ProviderTrustAggregate> aggregate(String providerCompanyId) async {
    final rows = await _db.rpc(
      'get_provider_trust_aggregate',
      params: {'p_provider_company_id': providerCompanyId},
    );
    final list = rows as List<dynamic>;
    if (list.isEmpty) {
      return ProviderTrustAggregate.empty(providerCompanyId);
    }
    return ProviderTrustAggregate.fromJson(
      Map<String, dynamic>.from(list.first as Map),
    );
  }

  Future<List<ProviderPublicReview>> listPublic(
    String providerCompanyId, {
    int limit = 20,
  }) async {
    final rows = await _db.rpc(
      'list_provider_reviews_public',
      params: {
        'p_provider_company_id': providerCompanyId,
        'p_limit': limit,
      },
    );
    return (rows as List<dynamic>)
        .map(
          (e) => ProviderPublicReview.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<ProviderReview> create({
    required String serviceRequestId,
    required int overallRating,
    String commentText = '',
  }) async {
    if (!isValidOverallRating(overallRating)) {
      throw ArgumentError('Rating must be between 1 and 5.');
    }
    final row = await _db.rpc(
      'create_provider_review',
      params: {
        'p_service_request_id': serviceRequestId,
        'p_overall_rating': overallRating,
        'p_comment_text': sanitizeReviewComment(commentText),
      },
    );
    return ProviderReview.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ProviderReview> update({
    required String reviewId,
    required int overallRating,
    String commentText = '',
  }) async {
    if (!isValidOverallRating(overallRating)) {
      throw ArgumentError('Rating must be between 1 and 5.');
    }
    final row = await _db.rpc(
      'update_provider_review',
      params: {
        'p_review_id': reviewId,
        'p_overall_rating': overallRating,
        'p_comment_text': sanitizeReviewComment(commentText),
      },
    );
    return ProviderReview.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<List<ProviderCertification>> listCertifications(
    String companyId,
  ) async {
    final rows = await _db
        .from('provider_certifications')
        .select()
        .eq('provider_company_id', companyId)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map(
          (e) => ProviderCertification.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<ProviderCertification> addCertification({
    required String providerCompanyId,
    required String title,
    String issuer = '',
    String identifier = '',
    String notes = '',
  }) async {
    final row = await _db
        .from('provider_certifications')
        .insert({
          'provider_company_id': providerCompanyId,
          'title': title.trim(),
          'issuer': issuer.trim(),
          'identifier': identifier.trim(),
          'status': 'claimed',
          'notes': notes.trim(),
        })
        .select()
        .single();
    return ProviderCertification.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteCertification({
    required String id,
    required String providerCompanyId,
  }) async {
    await _db
        .from('provider_certifications')
        .delete()
        .eq('id', id)
        .eq('provider_company_id', providerCompanyId);
  }
}
