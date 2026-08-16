import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/marketplace_provider.dart';
import '../../models/tracked_service.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_providers.dart';
import '../../providers/locations_providers.dart';
import '../../providers/billing_providers.dart';
import '../../providers/marketplace_providers.dart';
import '../../providers/service_types_providers.dart';
import '../../providers/workspace_providers.dart';

/// Explicit marketplace discovery — never the default preferred path.
class MarketplaceSearchPage extends ConsumerStatefulWidget {
  const MarketplaceSearchPage({
    super.key,
    this.trackedServiceId,
    this.locationId,
  });

  final String? trackedServiceId;
  final String? locationId;

  @override
  ConsumerState<MarketplaceSearchPage> createState() =>
      _MarketplaceSearchPageState();
}

class _MarketplaceSearchPageState extends ConsumerState<MarketplaceSearchPage> {
  final _serviceCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  var _bootstrapped = false;

  @override
  void dispose() {
    _serviceCtrl.dispose();
    _cityCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = contentPaddingFor(context);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final beneficiary = ref.watch(isBeneficiaryWorkspaceProvider);
    final entitlements = ref.watch(companyEntitlementsProvider);
    final state = ref.watch(marketplaceSearchProvider);

    if (!_bootstrapped) {
      _bootstrapped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _bootstrapEntry();
      });
    }

    if (!cloud) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.storefront_outlined,
            title: 'Marketplace',
            subtitle: 'Disponibil doar în modul cloud.',
          ),
        ),
      );
    }

    if (!entitlements.canUseMarketplace) {
      return ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EmptyState(
                  icon: Icons.lock_outline,
                  title: 'Marketplace',
                  subtitle:
                      'Planul curent nu include marketplace. '
                      'Vezi Setări → Plan & facturare pentru upgrade.',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go('/settings'),
                  child: const Text('Deschide planul'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (company == null || !company.isBeneficiary || !beneficiary) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.storefront_outlined,
            title: 'Marketplace',
            subtitle: 'Disponibil în workspace-ul de beneficiar.',
          ),
        ),
      );
    }

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const Text(
            'Caută prestatori publicați. Nu înlocuiește automat „Prestatorul meu”.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _serviceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Serviciu / nevoie (titlu ofertă)',
                    hintText: 'ex. PRAM, extinctor',
                  ),
                  onChanged: (v) => ref
                      .read(marketplaceSearchProvider.notifier)
                      .updateFilters(serviceQuery: v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _cityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Oraș / județ (opțional)',
                  ),
                  onChanged: (v) => ref
                      .read(marketplaceSearchProvider.notifier)
                      .updateFilters(city: v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nume prestator (opțional)',
                  ),
                  onChanged: (v) => ref
                      .read(marketplaceSearchProvider.notifier)
                      .updateFilters(providerName: v),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: state.loading
                      ? null
                      : () =>
                          ref.read(marketplaceSearchProvider.notifier).search(),
                  icon: state.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: const Text('Caută'),
                ),
              ],
            ),
          ),
          if (state.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              state.errorMessage!,
              style: const TextStyle(color: AppColors.kpiUrgent),
            ),
          ],
          const SizedBox(height: 16),
          if (state.searched && state.results.isEmpty && !state.loading)
            const EmptyState(
              icon: Icons.search_off_outlined,
              title: 'Niciun rezultat',
              subtitle:
                  'Încearcă alt text de serviciu sau lasă filtrul de oraș gol.',
            ),
          ...state.results.map(
            (hit) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _MarketplaceHitCard(
                hit: hit,
                trackedServiceId: widget.trackedServiceId ??
                    state.entry?.trackedServiceId,
                locationId: widget.locationId ?? state.entry?.locationId,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _bootstrapEntry() {
    final serviceId = widget.trackedServiceId;
    if (serviceId == null || serviceId.isEmpty) return;

    final services = ref.read(appStateProvider).trackedServices;
    TrackedService? service;
    for (final s in services) {
      if (s.id == serviceId) {
        service = s;
        break;
      }
    }
    if (service == null) return;

    final types = ref.read(serviceTypesProvider).items;
    String typeName = '';
    final typeId = service.serviceTypeId;
    if (typeId != null) {
      for (final t in types) {
        if (t.id == typeId) {
          typeName = t.name;
          break;
        }
      }
    }

    final locId = widget.locationId ?? service.locationId;
    String city = '';
    if (locId != null) {
      for (final loc in ref.read(locationsProvider).items) {
        if (loc.id == locId) {
          city = loc.city;
          break;
        }
      }
    }

    final entry = MarketplaceEntryContext(
      trackedServiceId: service.id,
      locationId: locId,
      serviceTypeId: typeId,
      serviceTitle: service.title,
      serviceTypeName: typeName,
      locationCity: city,
    );
    ref.read(marketplaceSearchProvider.notifier).setEntry(entry);
    _serviceCtrl.text = entry.serviceNeedQuery;
    _cityCtrl.text = entry.locationCity;
    ref.read(marketplaceSearchProvider.notifier).search();
  }
}

class _MarketplaceHitCard extends StatelessWidget {
  const _MarketplaceHitCard({
    required this.hit,
    this.trackedServiceId,
    this.locationId,
  });

  final MarketplaceSearchHit hit;
  final String? trackedServiceId;
  final String? locationId;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: InkWell(
        onTap: () {
          final qs = <String>[];
          if (trackedServiceId != null && trackedServiceId!.isNotEmpty) {
            qs.add('trackedServiceId=${Uri.encodeComponent(trackedServiceId!)}');
          }
          if (locationId != null && locationId!.isNotEmpty) {
            qs.add('locationId=${Uri.encodeComponent(locationId!)}');
          }
          final suffix = qs.isEmpty ? '' : '?${qs.join('&')}';
          context.push('/marketplace/providers/${hit.companyId}$suffix');
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hit.displayName,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            if (hit.matchedOfferingTitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(hit.matchedOfferingTitle),
            ],
            if (hit.coverageHint.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                hit.coverageHint,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              hit.pricingHint,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hit.trustHint,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            if (hit.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                hit.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
