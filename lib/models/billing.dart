import '../core/billing/company_entitlements.dart';
import 'json_readers.dart';

class BillingPlan {
  const BillingPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.entitlements,
    this.description = '',
    this.isPublic = true,
    this.sortOrder = 0,
  });

  final String id;
  final String code;
  final String name;
  final String description;
  final bool isPublic;
  final int sortOrder;
  final CompanyEntitlements entitlements;

  factory BillingPlan.fromJson(Map<String, dynamic> json) {
    final entsRaw = json['entitlements'];
    Map<String, dynamic>? entsMap;
    if (entsRaw is Map) {
      entsMap = Map<String, dynamic>.from(entsRaw);
    }
    return BillingPlan(
      id: requireString(json, const ['id']),
      code: requireString(json, const ['code']),
      name: requireString(json, const ['name']),
      description: readString(json, const ['description']) ?? '',
      isPublic: readBool(json, const ['isPublic', 'is_public']) ?? true,
      sortOrder: readInt(json, const ['sortOrder', 'sort_order']) ?? 0,
      entitlements: CompanyEntitlements.fromJson(entsMap),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'description': description,
        'is_public': isPublic,
        'sort_order': sortOrder,
        'entitlements': entitlements.toJson(),
      };
}

class CompanySubscription {
  const CompanySubscription({
    required this.id,
    required this.companyId,
    required this.planId,
    required this.status,
    required this.billingProvider,
    this.trialEndsAt,
    this.currentPeriodStart,
    this.currentPeriodEnd,
    this.cancelAtPeriodEnd = false,
    this.externalCustomerId,
    this.externalSubscriptionId,
    this.notes = '',
    this.plan,
  });

  final String id;
  final String companyId;
  final String planId;
  final SubscriptionStatus status;
  final BillingProviderKind billingProvider;
  final DateTime? trialEndsAt;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final bool cancelAtPeriodEnd;
  final String? externalCustomerId;
  final String? externalSubscriptionId;
  final String notes;
  final BillingPlan? plan;

  CompanyEntitlements get entitlements {
    if (!status.grantsAccess) {
      return const CompanyEntitlements();
    }
    return plan?.entitlements ?? const CompanyEntitlements();
  }

  factory CompanySubscription.fromJson(Map<String, dynamic> json) {
    BillingPlan? plan;
    final nested = json['billing_plans'] ?? json['plan'];
    if (nested is Map) {
      plan = BillingPlan.fromJson(Map<String, dynamic>.from(nested));
    }
    return CompanySubscription(
      id: requireString(json, const ['id']),
      companyId: requireString(json, const ['companyId', 'company_id']),
      planId: requireString(json, const ['planId', 'plan_id']),
      status: SubscriptionStatus.fromDb(readString(json, const ['status'])),
      billingProvider: BillingProviderKind.fromDb(
        readString(json, const ['billingProvider', 'billing_provider']),
      ),
      trialEndsAt: readDateTime(json, const ['trialEndsAt', 'trial_ends_at']),
      currentPeriodStart: readDateTime(
        json,
        const ['currentPeriodStart', 'current_period_start'],
      ),
      currentPeriodEnd: readDateTime(
        json,
        const ['currentPeriodEnd', 'current_period_end'],
      ),
      cancelAtPeriodEnd: readBool(
            json,
            const ['cancelAtPeriodEnd', 'cancel_at_period_end'],
          ) ??
          false,
      externalCustomerId: readString(
        json,
        const ['externalCustomerId', 'external_customer_id'],
      ),
      externalSubscriptionId: readString(
        json,
        const ['externalSubscriptionId', 'external_subscription_id'],
      ),
      notes: readString(json, const ['notes']) ?? '',
      plan: plan,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'company_id': companyId,
        'plan_id': planId,
        'status': status.dbValue,
        'billing_provider': billingProvider.dbValue,
        'cancel_at_period_end': cancelAtPeriodEnd,
        'notes': notes,
      };
}

class CompanyUsageCounts {
  const CompanyUsageCounts({
    this.locations = 0,
    this.trackedServices = 0,
    this.users = 0,
  });

  final int locations;
  final int trackedServices;
  final int users;

  factory CompanyUsageCounts.fromJson(Map<String, dynamic> json) {
    return CompanyUsageCounts(
      locations: readInt(json, const ['locations']) ?? 0,
      trackedServices: readInt(json, const ['tracked_services', 'trackedServices']) ??
          0,
      users: readInt(json, const ['users']) ?? 0,
    );
  }
}
