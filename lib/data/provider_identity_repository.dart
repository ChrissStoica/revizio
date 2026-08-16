import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/provider_coverage_area.dart';
import '../models/provider_profile.dart';
import '../models/provider_service_offering.dart';

/// Cloud CRUD for provider identity (profile, offerings, coverage).
class ProviderIdentityRepository {
  ProviderIdentityRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<ProviderProfile> ensureMine() async {
    final row = await _db.rpc('ensure_my_provider_profile');
    return ProviderProfile.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<ProviderProfile?> fetchForCompany(String companyId) async {
    final row = await _db
        .from('provider_profiles')
        .select()
        .eq('company_id', companyId)
        .maybeSingle();
    if (row == null) return null;
    return ProviderProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ProviderProfile> updateProfile(ProviderProfile profile) async {
    final row = await _db
        .from('provider_profiles')
        .update(profile.toSupabaseJson())
        .eq('id', profile.id)
        .eq('company_id', profile.companyId)
        .select()
        .single();
    return ProviderProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<ProviderServiceOffering>> listServices(String companyId) async {
    final rows = await _db
        .from('provider_services')
        .select()
        .eq('company_id', companyId)
        .order('title');
    return (rows as List<dynamic>)
        .map(
          (e) => ProviderServiceOffering.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<ProviderServiceOffering> createService({
    required String companyId,
    required String providerProfileId,
    required String title,
    String? serviceTypeId,
    String description = '',
    bool active = true,
    required String pricingMode,
    double? priceAmount,
    String currency = 'RON',
  }) async {
    final payload = {
      'company_id': companyId,
      'provider_profile_id': providerProfileId,
      'service_type_id': serviceTypeId,
      'title': title.trim(),
      'description': description,
      'active': active,
      'pricing_mode': pricingMode,
      'price_amount': priceAmount,
      'currency': currency,
    };
    final row = await _db
        .from('provider_services')
        .insert(payload)
        .select()
        .single();
    return ProviderServiceOffering.fromJson(Map<String, dynamic>.from(row));
  }

  Future<ProviderServiceOffering> updateService(
    ProviderServiceOffering service,
  ) async {
    final row = await _db
        .from('provider_services')
        .update(service.toSupabaseJson())
        .eq('id', service.id)
        .eq('company_id', service.companyId)
        .select()
        .single();
    return ProviderServiceOffering.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteService({
    required String companyId,
    required String serviceId,
  }) async {
    await _db
        .from('provider_services')
        .delete()
        .eq('id', serviceId)
        .eq('company_id', companyId);
  }

  Future<List<ProviderCoverageArea>> listCoverage(String companyId) async {
    final rows = await _db
        .from('provider_coverage')
        .select()
        .eq('company_id', companyId)
        .order('county')
        .order('city');
    return (rows as List<dynamic>)
        .map(
          (e) => ProviderCoverageArea.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<ProviderCoverageArea> createCoverage({
    required String companyId,
    required String providerProfileId,
    String city = '',
    String county = '',
    String notes = '',
  }) async {
    final row = await _db
        .from('provider_coverage')
        .insert({
          'company_id': companyId,
          'provider_profile_id': providerProfileId,
          'city': city.trim(),
          'county': county.trim(),
          'notes': notes.trim(),
        })
        .select()
        .single();
    return ProviderCoverageArea.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteCoverage({
    required String companyId,
    required String coverageId,
  }) async {
    await _db
        .from('provider_coverage')
        .delete()
        .eq('id', coverageId)
        .eq('company_id', companyId);
  }
}
