/// Publish / readiness rules for provider identity (M4).
library;

class ProviderPublishReadiness {
  const ProviderPublishReadiness({
    required this.canPublish,
    required this.reasons,
  });

  final bool canPublish;
  final List<String> reasons;

  static const ready = ProviderPublishReadiness(canPublish: true, reasons: []);
}

ProviderPublishReadiness evaluateProviderPublishReadiness({
  required bool companyIsProvider,
  required String companyName,
  required String displayName,
  required int activeOfferedServices,
}) {
  final reasons = <String>[];

  if (!companyIsProvider) {
    reasons.add('Firma trebuie să aibă capacitatea de prestator.');
  }

  final usableName = displayName.trim().isNotEmpty
      ? displayName.trim()
      : companyName.trim();
  if (usableName.isEmpty) {
    reasons.add('Completează numele afișat sau numele firmei.');
  }

  if (activeOfferedServices < 1) {
    reasons.add('Adaugă cel puțin un serviciu oferit activ.');
  }

  if (reasons.isEmpty) {
    return ProviderPublishReadiness.ready;
  }
  return ProviderPublishReadiness(canPublish: false, reasons: reasons);
}

enum ProviderPricingMode {
  fixed,
  from,
  quote;

  String get dbValue => name;

  String get labelRo {
    switch (this) {
      case ProviderPricingMode.fixed:
        return 'Preț fix';
      case ProviderPricingMode.from:
        return 'De la';
      case ProviderPricingMode.quote:
        return 'La cerere / ofertă';
    }
  }

  static ProviderPricingMode fromDb(String? raw) {
    switch (raw) {
      case 'fixed':
        return ProviderPricingMode.fixed;
      case 'from':
        return ProviderPricingMode.from;
      case 'quote':
      default:
        return ProviderPricingMode.quote;
    }
  }

  /// fixed/from require a non-negative amount; quote does not.
  bool isValidPrice(num? amount) {
    switch (this) {
      case ProviderPricingMode.quote:
        return true;
      case ProviderPricingMode.fixed:
      case ProviderPricingMode.from:
        return amount != null && amount >= 0;
    }
  }
}
