import '../core/marketplace/marketplace_text.dart';
import '../core/provider_identity/provider_publish_readiness.dart';
import '../core/trust/provider_trust.dart';
import 'json_readers.dart';
import 'provider_review.dart';

/// One published provider hit from `search_marketplace_providers`.
class MarketplaceSearchHit {
  const MarketplaceSearchHit({
    required this.companyId,
    required this.displayName,
    this.description = '',
    this.coverageSummary = '',
    this.companyCity = '',
    this.matchedOfferingId,
    this.matchedOfferingTitle = '',
    this.matchedOfferingDescription = '',
    this.matchedPricingMode = ProviderPricingMode.quote,
    this.matchedPriceAmount,
    this.matchedCurrency = 'RON',
    this.coverageLabels = '',
    this.coverageUnspecified = false,
    this.reviewCount = 0,
    this.averageRating,
  });

  final String companyId;
  final String displayName;
  final String description;
  final String coverageSummary;
  final String companyCity;
  final String? matchedOfferingId;
  final String matchedOfferingTitle;
  final String matchedOfferingDescription;
  final ProviderPricingMode matchedPricingMode;
  final double? matchedPriceAmount;
  final String matchedCurrency;
  final String coverageLabels;
  final bool coverageUnspecified;
  final int reviewCount;
  final double? averageRating;

  String get pricingHint {
    switch (matchedPricingMode) {
      case ProviderPricingMode.quote:
        return matchedPricingMode.labelRo;
      case ProviderPricingMode.fixed:
        if (matchedPriceAmount == null) return matchedPricingMode.labelRo;
        return '${matchedPriceAmount!.toStringAsFixed(0)} $matchedCurrency';
      case ProviderPricingMode.from:
        if (matchedPriceAmount == null) return matchedPricingMode.labelRo;
        return 'De la ${matchedPriceAmount!.toStringAsFixed(0)} $matchedCurrency';
    }
  }

  String get coverageHint {
    if (coverageLabels.isNotEmpty) return coverageLabels;
    if (coverageSummary.isNotEmpty) return coverageSummary;
    if (companyCity.isNotEmpty) return companyCity;
    if (coverageUnspecified) return 'Acoperire nespecificată';
    return '';
  }

  String get trustHint => trustSummaryLabel(
        reviewCount: reviewCount,
        averageRating: averageRating,
      );

  factory MarketplaceSearchHit.fromJson(Map<String, dynamic> json) {
    final amount = readNum(json, const [
      'matchedPriceAmount',
      'matched_price_amount',
    ]);
    final avg = readNum(json, const ['averageRating', 'average_rating']);
    return MarketplaceSearchHit(
      companyId: requireString(json, const ['companyId', 'company_id']),
      displayName: readString(json, const ['displayName', 'display_name']) ?? '',
      description: readString(json, const ['description']) ?? '',
      coverageSummary:
          readString(json, const ['coverageSummary', 'coverage_summary']) ?? '',
      companyCity: readString(json, const ['companyCity', 'company_city']) ?? '',
      matchedOfferingId: readString(
        json,
        const ['matchedOfferingId', 'matched_offering_id'],
      ),
      matchedOfferingTitle: readString(
            json,
            const ['matchedOfferingTitle', 'matched_offering_title'],
          ) ??
          '',
      matchedOfferingDescription: readString(
            json,
            const [
              'matchedOfferingDescription',
              'matched_offering_description',
            ],
          ) ??
          '',
      matchedPricingMode: ProviderPricingMode.fromDb(
        readString(json, const ['matchedPricingMode', 'matched_pricing_mode']),
      ),
      matchedPriceAmount: amount?.toDouble(),
      matchedCurrency:
          readString(json, const ['matchedCurrency', 'matched_currency']) ??
              'RON',
      coverageLabels:
          readString(json, const ['coverageLabels', 'coverage_labels']) ?? '',
      coverageUnspecified: readBool(
            json,
            const ['coverageUnspecified', 'coverage_unspecified'],
          ) ??
          false,
      reviewCount: readInt(json, const ['reviewCount', 'review_count']) ?? 0,
      averageRating: avg?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'company_id': companyId,
        'display_name': displayName,
        'description': description,
        'coverage_summary': coverageSummary,
        'company_city': companyCity,
        'matched_offering_id': matchedOfferingId,
        'matched_offering_title': matchedOfferingTitle,
        'matched_offering_description': matchedOfferingDescription,
        'matched_pricing_mode': matchedPricingMode.dbValue,
        'matched_price_amount': matchedPriceAmount,
        'matched_currency': matchedCurrency,
        'coverage_labels': coverageLabels,
        'coverage_unspecified': coverageUnspecified,
        'review_count': reviewCount,
        'average_rating': averageRating,
      };
}

class MarketplaceOfferingSummary {
  const MarketplaceOfferingSummary({
    required this.id,
    required this.title,
    this.description = '',
    this.pricingMode = ProviderPricingMode.quote,
    this.priceAmount,
    this.currency = 'RON',
  });

  final String id;
  final String title;
  final String description;
  final ProviderPricingMode pricingMode;
  final double? priceAmount;
  final String currency;

  factory MarketplaceOfferingSummary.fromJson(Map<String, dynamic> json) {
    final amount = readNum(json, const ['priceAmount', 'price_amount']);
    return MarketplaceOfferingSummary(
      id: requireString(json, const ['id']),
      title: requireString(json, const ['title']),
      description: readString(json, const ['description']) ?? '',
      pricingMode: ProviderPricingMode.fromDb(
        readString(json, const ['pricingMode', 'pricing_mode']),
      ),
      priceAmount: amount?.toDouble(),
      currency: readString(json, const ['currency']) ?? 'RON',
    );
  }
}

class MarketplaceCoverageRow {
  const MarketplaceCoverageRow({
    this.city = '',
    this.county = '',
    this.notes = '',
  });

  final String city;
  final String county;
  final String notes;

  String get label {
    final parts = [
      if (city.trim().isNotEmpty) city.trim(),
      if (county.trim().isNotEmpty) county.trim(),
    ];
    return parts.join(', ');
  }

  factory MarketplaceCoverageRow.fromJson(Map<String, dynamic> json) {
    return MarketplaceCoverageRow(
      city: readString(json, const ['city']) ?? '',
      county: readString(json, const ['county']) ?? '',
      notes: readString(json, const ['notes']) ?? '',
    );
  }
}

/// Published provider detail from `get_marketplace_provider_detail`.
class MarketplaceProviderDetail {
  const MarketplaceProviderDetail({
    required this.companyId,
    required this.displayName,
    this.description = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.coverageSummary = '',
    this.companyCity = '',
    this.isPublished = true,
    this.verificationStatus = ProviderVerificationStatus.unverified,
    this.reviewCount = 0,
    this.averageRating,
    this.offerings = const [],
    this.coverage = const [],
  });

  final String companyId;
  final String displayName;
  final String description;
  final String phone;
  final String email;
  final String website;
  final String coverageSummary;
  final String companyCity;
  final bool isPublished;
  final ProviderVerificationStatus verificationStatus;
  final int reviewCount;
  final double? averageRating;
  final List<MarketplaceOfferingSummary> offerings;
  final List<MarketplaceCoverageRow> coverage;

  String get trustHint => trustSummaryLabel(
        reviewCount: reviewCount,
        averageRating: averageRating,
      );

  factory MarketplaceProviderDetail.fromJson(Map<String, dynamic> json) {
    final offeringsRaw = json['offerings'];
    final coverageRaw = json['coverage'];
    final avg = readNum(json, const ['averageRating', 'average_rating']);
    return MarketplaceProviderDetail(
      companyId: requireString(json, const ['companyId', 'company_id']),
      displayName: readString(json, const ['displayName', 'display_name']) ?? '',
      description: readString(json, const ['description']) ?? '',
      phone: readString(json, const ['phone']) ?? '',
      email: readString(json, const ['email']) ?? '',
      website: readString(json, const ['website']) ?? '',
      coverageSummary:
          readString(json, const ['coverageSummary', 'coverage_summary']) ?? '',
      companyCity: readString(json, const ['companyCity', 'company_city']) ?? '',
      isPublished:
          readBool(json, const ['isPublished', 'is_published']) ?? true,
      verificationStatus: ProviderVerificationStatus.fromDb(
        readString(json, const ['verificationStatus', 'verification_status']),
      ),
      reviewCount: readInt(json, const ['reviewCount', 'review_count']) ?? 0,
      averageRating: avg?.toDouble(),
      offerings: offeringsRaw is List
          ? offeringsRaw
              .map(
                (e) => MarketplaceOfferingSummary.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList()
          : const [],
      coverage: coverageRaw is List
          ? coverageRaw
              .map(
                (e) => MarketplaceCoverageRow.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList()
          : const [],
    );
  }
}

/// Query params carried into marketplace from a tracked service.
class MarketplaceEntryContext {
  const MarketplaceEntryContext({
    required this.trackedServiceId,
    this.locationId,
    this.serviceTypeId,
    this.serviceTitle = '',
    this.serviceTypeName = '',
    this.locationCity = '',
  });

  final String trackedServiceId;
  final String? locationId;
  final String? serviceTypeId;
  final String serviceTitle;
  final String serviceTypeName;
  final String locationCity;

  /// Prefer type name, fall back to service title for offering text match.
  String get serviceNeedQuery {
    if (serviceTypeName.trim().isNotEmpty) return serviceTypeName.trim();
    return serviceTitle.trim();
  }

  /// Local filter helper (unit tests / offline sanity) — does not replace RPC.
  static bool wouldMatchLocally({
    required bool isProvider,
    required bool isPublished,
    required int activeOfferings,
    required String offeringTitle,
    String offeringDescription = '',
    String? serviceNeed,
    String? cityFilter,
    String coverageCity = '',
    String coverageCounty = '',
    String coverageSummary = '',
    String companyCity = '',
  }) {
    if (!isProvider || !isPublished || activeOfferings < 1) return false;
    if (!marketplaceOfferingMatchesServiceNeed(
      offeringTitle: offeringTitle,
      offeringDescription: offeringDescription,
      serviceNeedQuery: serviceNeed,
    )) {
      return false;
    }
    final city = normalizeMarketplaceText(cityFilter);
    if (city.isEmpty) return true;
    return marketplaceTextContains(coverageCity, city) ||
        marketplaceTextContains(coverageCounty, city) ||
        marketplaceTextContains(coverageSummary, city) ||
        marketplaceTextContains(companyCity, city);
  }
}
