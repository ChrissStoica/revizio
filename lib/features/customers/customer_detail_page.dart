import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/customer.dart';
import '../../models/inspection_operational_status.dart';
import '../../models/tracked_service.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import 'widgets/add_customer_dialog.dart';
import 'widgets/add_tracked_service_dialog.dart';
import 'widgets/operational_action_dialogs.dart';

class CustomerDetailPage extends ConsumerWidget {
  const CustomerDetailPage({super.key, required this.customerId});

  final String customerId;

  Future<bool> _confirmDelete(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Anulează'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.kpiExpired,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Șterge'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _editCustomer(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) async {
    final updated = await showDialog<Customer>(
      context: context,
      builder: (context) => AddCustomerDialog(initial: customer),
    );
    if (updated == null) return;
    try {
      await ref.read(appStateProvider.notifier).updateCustomer(updated);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Client actualizat'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _deleteCustomer(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Șterge clientul?',
      message:
          'Clientul „${customer.companyName}” și toate serviciile / istoricul '
          'asociate vor fi eliminate definitiv.',
    );
    if (!confirmed) return;
    try {
      await ref.read(appStateProvider.notifier).deleteCustomer(customer.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Client șters: ${customer.companyName}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.go('/customers');
    } catch (_) {}
  }

  Future<void> _addService(BuildContext context, WidgetRef ref) async {
    final customer = ref.read(customerByIdProvider(customerId));
    final draft = await showDialog<NewTrackedServiceDraft>(
      context: context,
      builder: (context) => AddTrackedServiceDialog(
        customerId: customerId,
        initialLocation: customer?.city ?? '',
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

  Future<void> _deleteService(
    BuildContext context,
    WidgetRef ref,
    TrackedService service,
  ) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Șterge serviciul?',
      message:
          'Ștergerea acestui serviciu va elimina și istoricul reviziilor asociate.',
    );
    if (!confirmed) return;
    try {
      await ref.read(appStateProvider.notifier).deleteTrackedService(service.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Serviciu șters'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _runPrimaryAction(
    BuildContext context,
    WidgetRef ref,
    TrackedServiceOverview overview,
  ) async {
    final inspection = overview.currentInspection;
    if (inspection == null) return;
    final notifier = ref.read(appStateProvider.notifier);

    switch (inspection.status) {
      case InspectionOperationalStatus.toContact:
        final notes = await showDialog<String>(
          context: context,
          builder: (context) => const ContactNotesDialog(),
        );
        if (notes == null) return;
        await notifier.markInspectionContacted(
          inspectionId: inspection.id,
          contactNotes: notes,
        );
      case InspectionOperationalStatus.contacted:
        final result =
            await showDialog<({DateTime scheduledDate, String notes})>(
          context: context,
          builder: (context) => const ScheduleInspectionDialog(),
        );
        if (result == null) return;
        await notifier.scheduleInspection(
          inspectionId: inspection.id,
          scheduledDate: result.scheduledDate,
          notes: result.notes,
        );
      case InspectionOperationalStatus.scheduled:
        final result =
            await showDialog<({DateTime completedDate, String notes})>(
          context: context,
          builder: (context) => const CompleteInspectionDialog(),
        );
        if (result == null) return;
        await notifier.completeInspection(
          inspectionId: inspection.id,
          completedDate: result.completedDate,
          notes: result.notes,
        );
      case InspectionOperationalStatus.completed:
      case InspectionOperationalStatus.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(customerByIdProvider(customerId));
    final services = ref.watch(trackedServicesForCustomerProvider(customerId));
    final inspections = ref.watch(serviceInspectionsProvider);
    final padding = contentPaddingFor(context);

    if (customer == null) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.person_off_outlined,
            title: 'Client negăsit',
          ),
        ),
      );
    }

    final overviews = [
      for (final service in services)
        TrackedServiceOverview(
          service: service,
          currentInspection: currentOpenInspection(inspections, service.id),
          customer: customer,
        ),
    ]..sort((a, b) {
        final ad = a.dueDate ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.dueDate ?? DateTime.fromMillisecondsSinceEpoch(0);
        return ad.compareTo(bd);
      });

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          PageHeader(
            title: customer.companyName,
            subtitle: 'Detalii client și servicii urmărite',
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go('/customers'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Înapoi'),
              ),
              OutlinedButton.icon(
                onPressed: () => _editCustomer(context, ref, customer),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editează'),
              ),
              OutlinedButton.icon(
                onPressed: () => _deleteCustomer(context, ref, customer),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Șterge'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(label: 'Contact', value: customer.contactName),
                _InfoRow(label: 'Telefon', value: customer.phone),
                _InfoRow(label: 'Email', value: customer.email),
                _InfoRow(label: 'Adresă', value: customer.address),
                _InfoRow(label: 'Oraș', value: customer.city),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Servicii urmărite',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _addService(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Adaugă serviciu'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (overviews.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.handyman_outlined,
                title: 'Niciun serviciu urmărit',
                subtitle: 'Adaugă un serviciu recurent pentru acest client.',
              ),
            )
          else
            ...overviews.map(
              (overview) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TrackedServiceCard(
                  overview: overview,
                  onDetails: () => context.go(
                    '/customers/$customerId/services/${overview.service.id}',
                  ),
                  onPrimaryAction: () => _runPrimaryAction(context, ref, overview),
                  onDelete: () =>
                      _deleteService(context, ref, overview.service),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackedServiceCard extends StatelessWidget {
  const _TrackedServiceCard({
    required this.overview,
    required this.onDetails,
    required this.onPrimaryAction,
    required this.onDelete,
  });

  final TrackedServiceOverview overview;
  final VoidCallback onDetails;
  final VoidCallback onPrimaryAction;
  final VoidCallback onDelete;

  String? get _actionLabel {
    final status = overview.operationalStatus;
    if (status == null) return null;
    switch (status) {
      case InspectionOperationalStatus.toContact:
        return 'Contactează';
      case InspectionOperationalStatus.contacted:
        return 'Programează';
      case InspectionOperationalStatus.scheduled:
        return 'Efectuat';
      case InspectionOperationalStatus.completed:
      case InspectionOperationalStatus.cancelled:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = overview.service;
    final due = overview.dueDate;
    final temporal = overview.temporalStatus;
    final operational = overview.operationalStatus;
    final days = overview.daysRemaining;
    final actionLabel = _actionLabel;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  service.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              HoverIconButton(
                icon: Icons.delete_outline,
                tooltip: 'Șterge',
                onPressed: onDelete,
                color: AppColors.kpiExpired,
              ),
            ],
          ),
          if (service.serviceTypeName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              service.serviceTypeName,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (trackedServiceLocationLabel(service).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              trackedServiceLocationLabel(service),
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (temporal != null) StatusBadge(status: temporal),
              if (operational != null) OperationalBadge(status: operational),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (actionLabel != null)
                FilledButton(
                  onPressed: onPrimaryAction,
                  child: Text(actionLabel),
                ),
              OutlinedButton(
                onPressed: onDetails,
                child: const Text('Detalii'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
