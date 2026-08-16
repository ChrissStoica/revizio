import '../core/provider_identity/provider_publish_readiness.dart';
import 'json_readers.dart';

class ProviderServiceOffering {
  const ProviderServiceOffering({
    required this.id,
    required this.companyId,
    required this.providerProfileId,
    required this.title,
    this.serviceTypeId,
    this.description = '',
    this.active = true,
    this.pricingMode = ProviderPricingMode.quote,
    this.priceAmount,
    this.currency = 'RON',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String companyId;
  final String providerProfileId;
  final String? serviceTypeId;
  final String title;
  final String description;
  final bool active;
  final ProviderPricingMode pricingMode;
  final double? priceAmount;
  final String currency;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ProviderServiceOffering.fromJson(Map<String, dynamic> json) {
    final amount = readNum(json, const ['priceAmount', 'price_amount']);
    return ProviderServiceOffering(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      providerProfileId: requireString(
        json,
        const ['providerProfileId', 'provider_profile_id'],
      ),
      serviceTypeId: readString(json, const ['serviceTypeId', 'service_type_id']),
      title: requireString(json, const ['title']),
      description: readString(json, const ['description']) ?? '',
      active: readBool(json, const ['active']) ?? true,
      pricingMode: ProviderPricingMode.fromDb(
        readString(json, const ['pricingMode', 'pricing_mode']),
      ),
      priceAmount: amount?.toDouble(),
      currency: readString(json, const ['currency']) ?? 'RON',
      createdAt: readDateTime(json, const ['createdAt', 'created_at']),
      updatedAt: readDateTime(json, const ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toSupabaseJson({bool includeId = false}) {
    return {
      if (includeId) 'id': id,
      'company_id': companyId,
      'provider_profile_id': providerProfileId,
      'service_type_id': serviceTypeId,
      'title': title,
      'description': description,
      'active': active,
      'pricing_mode': pricingMode.dbValue,
      'price_amount': priceAmount,
      'currency': currency,
    };
  }

  Map<String, dynamic> toJson() => toSupabaseJson(includeId: true);

  ProviderServiceOffering copyWith({
    String? id,
    String? companyId,
    String? providerProfileId,
    String? serviceTypeId,
    bool clearServiceTypeId = false,
    String? title,
    String? description,
    bool? active,
    ProviderPricingMode? pricingMode,
    double? priceAmount,
    bool clearPriceAmount = false,
    String? currency,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProviderServiceOffering(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      providerProfileId: providerProfileId ?? this.providerProfileId,
      serviceTypeId:
          clearServiceTypeId ? null : (serviceTypeId ?? this.serviceTypeId),
      title: title ?? this.title,
      description: description ?? this.description,
      active: active ?? this.active,
      pricingMode: pricingMode ?? this.pricingMode,
      priceAmount:
          clearPriceAmount ? null : (priceAmount ?? this.priceAmount),
      currency: currency ?? this.currency,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
