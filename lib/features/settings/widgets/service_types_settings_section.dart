import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/service_type.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/service_types_providers.dart';
import 'service_type_form_dialog.dart';

class ServiceTypesSettingsSection extends ConsumerWidget {
  const ServiceTypesSettingsSection({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<ServiceTypeFormResult>(
      context: context,
      builder: (context) => const ServiceTypeFormDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(serviceTypesProvider.notifier).add(
            name: result.name,
            defaultRecurrenceMonths: result.defaultRecurrenceMonths,
            defaultNotificationDays: result.defaultNotificationDays,
            active: result.active,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tip de serviciu adăugat'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ServiceType type,
  ) async {
    final result = await showDialog<ServiceTypeFormResult>(
      context: context,
      builder: (context) => ServiceTypeFormDialog(initial: type),
    );
    if (result == null) return;
    try {
      await ref.read(serviceTypesProvider.notifier).updateType(
            type.copyWith(
              name: result.name,
              defaultRecurrenceMonths: result.defaultRecurrenceMonths,
              defaultNotificationDays: result.defaultNotificationDays,
              active: result.active,
            ),
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tip de serviciu actualizat'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    ServiceType type,
  ) async {
    try {
      await ref
          .read(serviceTypesProvider.notifier)
          .setActive(type.id, !type.active);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            type.active ? 'Tip dezactivat' : 'Tip activat',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ServiceType type,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Șterge tipul?'),
        content: Text(
          '„${type.name}” va fi șters doar dacă nu este folosit de nicio revizie. '
          'Altfel, dezactivează-l.',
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
      await ref.read(serviceTypesProvider.notifier).deleteType(type);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tip de serviciu șters'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final state = ref.watch(serviceTypesProvider);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tipuri de servicii',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (cloud)
                FilledButton.icon(
                  onPressed: state.saving ? null : () => _add(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Adaugă'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (!cloud)
            const Text(
              'Disponibil după configurarea Supabase și autentificare.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          else if (state.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.items.isEmpty)
            const EmptyState(
              icon: Icons.handyman_outlined,
              title: 'Niciun tip de serviciu',
              subtitle: 'Adaugă tipurile pe care le oferi clienților.',
            )
          else
            ...[
              for (final type in state.items) ...[
                const SizedBox(height: 8),
                _ServiceTypeTile(
                  type: type,
                  busy: state.saving,
                  onEdit: () => _edit(context, ref, type),
                  onToggle: () => _toggle(context, ref, type),
                  onDelete: () => _delete(context, ref, type),
                ),
              ],
            ],
        ],
      ),
    );
  }
}

class _ServiceTypeTile extends StatelessWidget {
  const _ServiceTypeTile({
    required this.type,
    required this.busy,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final ServiceType type;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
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
                  type.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: type.active
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  type.active ? 'Activ' : 'Inactiv',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: type.active
                        ? const Color(0xFF166534)
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Periodicitate: ${type.defaultRecurrenceMonths} luni · '
            'Notificare: ${type.defaultNotificationDays} zile',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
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
              OutlinedButton.icon(
                onPressed: busy ? null : onToggle,
                icon: Icon(
                  type.active
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  size: 18,
                ),
                label: Text(type.active ? 'Dezactivează' : 'Activează'),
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
