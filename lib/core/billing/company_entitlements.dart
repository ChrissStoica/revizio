/// Centralized company entitlements (M10). Never check plan codes in UI.
library;

class CompanyEntitlements {
  const CompanyEntitlements({
    this.canUseMarketplace = false,
    this.canUseContracts = false,
    this.canUseProviderProfile = true,
    this.maxLocations = 0,
    this.maxTrackedServices = 0,
    this.maxUsers = 0,
  });

  final bool canUseMarketplace;
  final bool canUseContracts;
  final bool canUseProviderProfile;

  /// `-1` means unlimited.
  final int maxLocations;
  final int maxTrackedServices;
  final int maxUsers;

  static const localDemo = CompanyEntitlements(
    canUseMarketplace: false,
    canUseContracts: false,
    canUseProviderProfile: true,
    maxLocations: -1,
    maxTrackedServices: -1,
    maxUsers: -1,
  );

  /// Grandfathered / full access (when subscription successfully loaded as legacy/paid).
  static const fullAccess = CompanyEntitlements(
    canUseMarketplace: true,
    canUseContracts: true,
    canUseProviderProfile: true,
    maxLocations: -1,
    maxTrackedServices: -1,
    maxUsers: -1,
  );

  /// Fail-closed UI default when subscription is unknown/unavailable.
  /// Mirrors seeded `free` plan — never unlock paid gates on load error.
  static const freeDefault = CompanyEntitlements(
    canUseMarketplace: false,
    canUseContracts: false,
    canUseProviderProfile: true,
    maxLocations: 5,
    maxTrackedServices: 50,
    maxUsers: 3,
  );

  factory CompanyEntitlements.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) {
      return const CompanyEntitlements();
    }
    bool readBool(String key, {bool fallback = false}) {
      final v = json[key];
      if (v is bool) return v;
      if (v is String) return v.toLowerCase() == 'true';
      return fallback;
    }

    int readLimit(String key, {int fallback = 0}) {
      final v = json[key];
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? fallback;
      return fallback;
    }

    return CompanyEntitlements(
      canUseMarketplace: readBool('can_use_marketplace'),
      canUseContracts: readBool('can_use_contracts'),
      canUseProviderProfile: readBool(
        'can_use_provider_profile',
        fallback: true,
      ),
      maxLocations: readLimit('max_locations'),
      maxTrackedServices: readLimit('max_tracked_services'),
      maxUsers: readLimit('max_users'),
    );
  }

  Map<String, dynamic> toJson() => {
        'can_use_marketplace': canUseMarketplace,
        'can_use_contracts': canUseContracts,
        'can_use_provider_profile': canUseProviderProfile,
        'max_locations': maxLocations,
        'max_tracked_services': maxTrackedServices,
        'max_users': maxUsers,
      };

  bool isUnlimited(int limit) => limit < 0;

  bool withinLimit({required int used, required int limit}) {
    if (isUnlimited(limit)) return true;
    return used < limit;
  }

  String formatLimit(int limit) => isUnlimited(limit) ? 'Nelimitat' : '$limit';
}

enum SubscriptionStatus {
  trial,
  active,
  pastDue,
  cancelled,
  expired;

  String get dbValue {
    switch (this) {
      case SubscriptionStatus.pastDue:
        return 'past_due';
      default:
        return name;
    }
  }

  String get labelRo {
    switch (this) {
      case SubscriptionStatus.trial:
        return 'Perioadă de încercare';
      case SubscriptionStatus.active:
        return 'Activ';
      case SubscriptionStatus.pastDue:
        return 'Plată restantă';
      case SubscriptionStatus.cancelled:
        return 'Anulat';
      case SubscriptionStatus.expired:
        return 'Expirat';
    }
  }

  bool get grantsAccess =>
      this == SubscriptionStatus.trial || this == SubscriptionStatus.active;

  static SubscriptionStatus fromDb(String? raw) {
    switch (raw) {
      case 'trial':
        return SubscriptionStatus.trial;
      case 'past_due':
        return SubscriptionStatus.pastDue;
      case 'cancelled':
        return SubscriptionStatus.cancelled;
      case 'expired':
        return SubscriptionStatus.expired;
      case 'active':
      default:
        return SubscriptionStatus.active;
    }
  }
}

enum BillingProviderKind {
  manual,
  stripe,
  lemonsqueezy,
  paddle,
  other;

  String get dbValue {
    switch (this) {
      case BillingProviderKind.lemonsqueezy:
        return 'lemonsqueezy';
      default:
        return name;
    }
  }

  String get labelRo {
    switch (this) {
      case BillingProviderKind.manual:
        return 'Manual / admin';
      case BillingProviderKind.stripe:
        return 'Stripe';
      case BillingProviderKind.lemonsqueezy:
        return 'Lemon Squeezy';
      case BillingProviderKind.paddle:
        return 'Paddle';
      case BillingProviderKind.other:
        return 'Alt provider';
    }
  }

  static BillingProviderKind fromDb(String? raw) {
    switch (raw) {
      case 'stripe':
        return BillingProviderKind.stripe;
      case 'lemonsqueezy':
        return BillingProviderKind.lemonsqueezy;
      case 'paddle':
        return BillingProviderKind.paddle;
      case 'other':
        return BillingProviderKind.other;
      case 'manual':
      default:
        return BillingProviderKind.manual;
    }
  }
}
