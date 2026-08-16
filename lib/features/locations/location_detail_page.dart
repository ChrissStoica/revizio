import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/location.dart';
import '../../models/tracked_service.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/locations_providers.dart';
import '../customers/widgets/add_tracked_service_dialog.dart';

class LocationDetailPage extends ConsumerWidget {
  const LocationDetailPage({super.key, required this.locationId});

  final String locationId;

  CompanyLocation? _findLocation(List<CompanyLocation> items) {
    for (final loc in items) {
      if (loc.id == locationId) return loc;
    }
    return null;
  }

  Future<void> _addService(
    BuildContext context,
    WidgetRef ref,
    CompanyLocation location,
  ) async {
    final draft = await showDialog<NewTrackedServiceDraft>(
      context: context,
      builder: (context) => AddTrackedServiceDialog(
        locationId: location.id,
        initialLocationName: location.name,
      ),
    );
    if (draft == null) return;
    try {
      await ref.read(appStateProvider.notifier).createTrackedService(
            draft: draft.service,
            lastInspectionDate: draft.lastInspectionDate,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Serviciu adăugat'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final location = _findLocation(ref.watch(locationsProvider).items);
    final services = ref.watch(trackedServicesForLocationProvider(locationId));
    final inspections = ref.watch(serviceInspectionsProvider);

    if (location == null) {
      return ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EmptyState(
                icon: Icons.place_outlined,
                title: 'Locație inexistentă',
                subtitle: 'Locația nu a fost găsită.',
              ),
              TextButton(
                onPressed: () => context.go('/locations'),
                child: const Text('Înapoi'),
              ),
            ],
          ),
        ),
      );
    }

    final subtitleParts = <String>[
      if (location.city.isNotEmpty) location.city,
      if (location.address.isNotEmpty) location.address,
    ];

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          PageHeader(
            title: location.name,
            subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
            actions: [
              FilledButton.icon(
                onPressed: () => _addService(context, ref, location),
                icon: const Icon(Icons.add),
                label: const Text('Adaugă serviciu'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (services.isEmpty)
            const EmptyState(
              icon: Icons.handyman_outlined,
              title: 'Niciun serviciu',
              subtitle: 'Adaugă ce trebuie verificat la această locație.',
            )
          else
            for (final service in services) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SectionCard(
                  child: InkWell(
                    onTap: () =>
                        context.go(trackedServiceDetailPath(service)),
                    child: _ServiceSummary(
                      service: service,
                      overview: TrackedServiceOverview(
                        service: service,
                        currentInspection:
                            currentOpenInspection(inspections, service.id),
                      ),
                    ),
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _ServiceSummary extends StatelessWidget {
  const _ServiceSummary({
    required this.service,
    required this.overview,
  });

  final TrackedService service;
  final TrackedServiceOverview overview;

  @override
  Widget build(BuildContext context) {
    final due = overview.dueDate;
    final days = overview.daysRemaining;
    final label = trackedServiceLocationLabel(service);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          service.title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        if (service.serviceTypeName.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            service.serviceTypeName,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
        if (label.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
        const SizedBox(height: 10),
        if (due != null)
          Text(
            'Următoarea scadență: ${formatDate(due)}'
            '${days == null ? '' : ' · ${daysRemainingLabel(days)}'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          )
        else
          const Text(
            'Fără scadență deschisă',
            style: TextStyle(color: AppColors.textSecondary),
          ),
      ],
    );
  }
}
