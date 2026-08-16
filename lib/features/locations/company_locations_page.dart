import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/locations_providers.dart';
import '../../providers/workspace_providers.dart';

class CompanyLocationsPage extends ConsumerWidget {
  const CompanyLocationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final locations = ref.watch(locationsProvider);
    final beneficiary = ref.watch(isBeneficiaryWorkspaceProvider);

    if (!beneficiary) {
      return ColoredBox(
        color: AppColors.surface,
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
            const PageHeader(
              title: 'Locații',
              subtitle: 'Comută pe spațiul Beneficiar pentru a gestiona '
                  'serviciile proprii pe locații.',
            ),
            const SizedBox(height: 24),
            EmptyState(
              icon: Icons.swap_horiz,
              title: 'Spațiu prestator activ',
              subtitle: 'Locațiile firmei pot fi editate și din Setări. '
                  'Pentru scadențe proprii, activează spațiul Beneficiar '
                  '(switch în antet) sau deschide Setări.',
            ),
            const SizedBox(height: 16),
            Center(
              child: FilledButton(
                onPressed: () => context.go('/settings'),
                child: const Text('Deschide Setări'),
              ),
            ),
          ],
        ),
      );
    }

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const PageHeader(
            title: 'Locațiile mele',
            subtitle: 'Puncte de lucru și serviciile pe care le urmărești.',
          ),
          const SizedBox(height: 16),
          if (locations.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (locations.items.isEmpty)
            const EmptyState(
              icon: Icons.place_outlined,
              title: 'Nicio locație',
              subtitle: 'Adaugă o locație din Setări.',
            )
          else
            for (final loc in locations.items) ...[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.go('/locations/${loc.id}'),
                  borderRadius: BorderRadius.circular(12),
                  child: SectionCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      loc.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                  if (loc.isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDBEAFE),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Implicită',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1D4ED8),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (loc.city.isNotEmpty ||
                                  loc.address.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  [
                                    if (loc.city.isNotEmpty) loc.city,
                                    if (loc.address.isNotEmpty) loc.address,
                                  ].join(' · '),
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Consumer(
                                builder: (context, ref, _) {
                                  final count = ref
                                      .watch(
                                        trackedServicesForLocationProvider(
                                          loc.id,
                                        ),
                                      )
                                      .length;
                                  return Text(
                                    '$count servicii urmărite',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}
