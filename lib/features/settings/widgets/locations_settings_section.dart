import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/location.dart';
import '../../../providers/billing_providers.dart';
import '../../../providers/locations_providers.dart';
import 'location_form_dialog.dart';

class LocationsSettingsSection extends ConsumerWidget {
  const LocationsSettingsSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<LocationFormResult>(
      context: context,
      builder: (context) => const LocationFormDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(locationsProvider.notifier).add(
            name: result.name,
            address: result.address,
            city: result.city,
            notes: result.notes,
            isDefault: result.isDefault,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Locație adăugată'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    CompanyLocation location,
  ) async {
    final result = await showDialog<LocationFormResult>(
      context: context,
      builder: (context) => LocationFormDialog(initial: location),
    );
    if (result == null) return;
    try {
      await ref.read(locationsProvider.notifier).updateLocation(
            location.copyWith(
              name: result.name,
              address: result.address,
              city: result.city,
              notes: result.notes,
              isDefault: result.isDefault,
            ),
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Locație actualizată'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _setDefault(
    BuildContext context,
    WidgetRef ref,
    CompanyLocation location,
  ) async {
    try {
      await ref.read(locationsProvider.notifier).setDefault(location.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Locație implicită actualizată'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CompanyLocation location,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Șterge locația?'),
        content: Text(
          '„${location.name}” va fi ștearsă. '
          'Nu poți șterge ultima locație sau pe cea implicită.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anulează'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.kpiExpired,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Șterge'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(locationsProvider.notifier).deleteLocation(location);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Locație ștearsă'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(locationsProvider);
    final ents = ref.watch(companyEntitlementsProvider);
    final atLocationLimit = !ents.withinLimit(
      used: state.items.length,
      limit: ents.maxLocations,
    );

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Locații',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton.icon(
                onPressed: (state.saving || atLocationLimit)
                    ? null
                    : () => _add(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Adaugă'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            atLocationLimit
                ? 'Ai atins limita de locații a planului '
                    '(${ents.formatLimit(ents.maxLocations)}). '
                    'Upgrade din Plan & facturare.'
                : 'Punctele de lucru ale firmei (ex. Sibiu, Brașov). '
                    'Detaliul pe client rămâne pe fiecare serviciu.',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          if (state.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.items.isEmpty)
            const EmptyState(
              icon: Icons.place_outlined,
              title: 'Nicio locație',
              subtitle: 'Adaugă cel puțin o locație a firmei.',
            )
          else
            for (final location in state.items) ...[
              const SizedBox(height: 8),
              _LocationTile(
                location: location,
                busy: state.saving,
                onEdit: () => _edit(context, ref, location),
                onSetDefault: location.isDefault
                    ? null
                    : () => _setDefault(context, ref, location),
                onDelete: () => _delete(context, ref, location),
              ),
            ],
        ],
      ),
    );
  }
}

class _LocationTile extends StatelessWidget {
  const _LocationTile({
    required this.location,
    required this.busy,
    required this.onEdit,
    required this.onSetDefault,
    required this.onDelete,
  });

  final CompanyLocation location;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback? onSetDefault;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      if (location.city.isNotEmpty) location.city,
      if (location.address.isNotEmpty) location.address,
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  location.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (location.isDefault)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDBEAFE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Implicită',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                ),
            ],
          ),
          if (subtitleParts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              subtitleParts.join(' · '),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editează'),
              ),
              if (onSetDefault != null)
                OutlinedButton.icon(
                  onPressed: busy ? null : onSetDefault,
                  icon: const Icon(Icons.star_outline, size: 18),
                  label: const Text('Implicită'),
                ),
              OutlinedButton.icon(
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Șterge'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.kpiExpired,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
