import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/billing/company_entitlements.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/billing.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/billing_providers.dart';

/// Settings → Plan & facturare (no live checkout).
class BillingSettingsSection extends ConsumerWidget {
  const BillingSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final billing = ref.watch(billingProvider);
    final ents = ref.watch(companyEntitlementsProvider);
    final dateFmt = DateFormat('dd.MM.yyyy');

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Plan & facturare',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (cloud)
                IconButton(
                  tooltip: 'Reîncarcă',
                  onPressed: billing.loading
                      ? null
                      : () => ref.read(billingProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (!cloud) ...[
            const Text(
              'Mod local: plan demo fără marketplace/contracte. '
              'Abonamentele cloud apar după conectarea la Supabase.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            _UsageLine(
              label: 'Marketplace',
              value: ents.canUseMarketplace ? 'Inclus' : 'Indisponibil',
            ),
            _UsageLine(
              label: 'Contracte',
              value: ents.canUseContracts ? 'Inclus' : 'Indisponibil',
            ),
          ] else if (billing.loading && billing.subscription == null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ] else ...[
            if (billing.errorMessage != null) ...[
              Text(
                billing.errorMessage!,
                style: const TextStyle(color: AppColors.kpiUrgent),
              ),
              const SizedBox(height: 8),
              const Text(
                'Dacă migrarea de facturare nu e aplicată încă, planurile '
                'premium apar blocate până la sincronizare (fail-closed).',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 12),
            ],
            _CurrentPlanBlock(
              subscription: billing.subscription,
              entitlements: ents,
              usage: billing.usage,
              dateFmt: dateFmt,
            ),
            const SizedBox(height: 16),
            const Text(
              'Planuri disponibile',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Plățile automate nu sunt active. Upgrade-ul se face manual '
              'de către echipa Revizio (fără checkout în aplicație).',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            if (billing.plans.isEmpty)
              const Text(
                'Nu există planuri publice încă.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              ...billing.plans.map(
                (p) => _PlanTile(
                  plan: p,
                  isCurrent: billing.subscription?.plan?.code == p.code,
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Contactează-ne pentru upgrade. '
                      'Checkout-ul live vine după validarea modelului comercial.',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              icon: const Icon(Icons.mail_outline),
              label: const Text('Contactează-ne / Upgrade disponibil în curând'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CurrentPlanBlock extends StatelessWidget {
  const _CurrentPlanBlock({
    required this.subscription,
    required this.entitlements,
    required this.usage,
    required this.dateFmt,
  });

  final CompanySubscription? subscription;
  final CompanyEntitlements entitlements;
  final CompanyUsageCounts usage;
  final DateFormat dateFmt;

  @override
  Widget build(BuildContext context) {
    final planName = subscription?.plan?.name ?? '—';
    final status = subscription?.status.labelRo ?? '—';
    final provider = subscription?.billingProvider.labelRo ?? '—';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Plan curent: $planName',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 6),
        Text(
          'Status: $status · Provider: $provider',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        if (subscription?.trialEndsAt != null) ...[
          const SizedBox(height: 4),
          Text(
            'Trial până la ${dateFmt.format(subscription!.trialEndsAt!.toLocal())}',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
        if (subscription?.currentPeriodEnd != null) ...[
          const SizedBox(height: 4),
          Text(
            'Perioadă până la ${dateFmt.format(subscription!.currentPeriodEnd!.toLocal())}',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
        const SizedBox(height: 12),
        _UsageLine(
          label: 'Locații',
          value:
              '${usage.locations} / ${entitlements.formatLimit(entitlements.maxLocations)}',
        ),
        _UsageLine(
          label: 'Servicii urmărite',
          value:
              '${usage.trackedServices} / ${entitlements.formatLimit(entitlements.maxTrackedServices)}',
        ),
        _UsageLine(
          label: 'Utilizatori',
          value:
              '${usage.users} / ${entitlements.formatLimit(entitlements.maxUsers)}',
        ),
        _UsageLine(
          label: 'Marketplace',
          value: entitlements.canUseMarketplace ? 'Inclus' : 'Necesită upgrade',
        ),
        _UsageLine(
          label: 'Contracte',
          value: entitlements.canUseContracts ? 'Inclus' : 'Necesită upgrade',
        ),
      ],
    );
  }
}

class _UsageLine extends StatelessWidget {
  const _UsageLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, required this.isCurrent});

  final BillingPlan plan;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final e = plan.entitlements;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: isCurrent ? AppColors.primary : AppColors.border,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plan.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (isCurrent)
                    const Text(
                      'Curent',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              if (plan.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  plan.description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                'Marketplace: ${e.canUseMarketplace ? 'da' : 'nu'} · '
                'Contracte: ${e.canUseContracts ? 'da' : 'nu'} · '
                'Locații: ${e.formatLimit(e.maxLocations)}',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
