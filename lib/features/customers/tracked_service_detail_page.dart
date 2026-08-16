import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/utils/revision_status.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/inspection_operational_status.dart';
import '../../models/service_inspection.dart';
import '../../models/tracked_service.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import 'widgets/operational_action_dialogs.dart';
import 'widgets/preferred_provider_section.dart';
import 'widgets/provider_review_section.dart';
import 'widgets/service_contract_section.dart';
import 'widgets/service_request_section.dart';

class TrackedServiceDetailPage extends ConsumerWidget {
  const TrackedServiceDetailPage({
    super.key,
    required this.serviceId,
    this.customerId,
    this.locationId,
  });

  final String? customerId;
  final String? locationId;
  final String serviceId;

  String _backPath(TrackedService service) {
    final c = customerId ?? service.customerId;
    if (c != null && c.isNotEmpty) return '/customers/$c';
    final l = locationId ?? service.locationId;
    if (l != null && l.isNotEmpty) return '/locations/$l';
    return '/revisions';
  }

  Future<void> _deleteService(
    BuildContext context,
    WidgetRef ref,
    TrackedService service,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Șterge serviciul?'),
        content: Text(
          'Ștergerea serviciului „${service.title}” va elimina și istoricul '
          'reviziilor asociate. Această acțiune nu poate fi anulată.',
        ),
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
    if (confirmed != true) return;
    try {
      await ref.read(appStateProvider.notifier).deleteTrackedService(service.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Serviciu șters'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.go(_backPath(service));
    } catch (_) {}
  }

  Future<void> _contact(
    BuildContext context,
    WidgetRef ref,
    ServiceInspection inspection,
  ) async {
    final notes = await showDialog<String>(
      context: context,
      builder: (context) => const ContactNotesDialog(),
    );
    if (notes == null) return;
    try {
      await ref.read(appStateProvider.notifier).markInspectionContacted(
            inspectionId: inspection.id,
            contactNotes: notes,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Marcat ca contactat'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _schedule(
    BuildContext context,
    WidgetRef ref,
    ServiceInspection inspection,
  ) async {
    final result = await showDialog<({DateTime scheduledDate, String notes})>(
      context: context,
      builder: (context) => const ScheduleInspectionDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(appStateProvider.notifier).scheduleInspection(
            inspectionId: inspection.id,
            scheduledDate: result.scheduledDate,
            notes: result.notes,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Programare salvată'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  Future<void> _complete(
    BuildContext context,
    WidgetRef ref,
    ServiceInspection inspection,
  ) async {
    final result = await showDialog<({DateTime completedDate, String notes})>(
      context: context,
      builder: (context) => const CompleteInspectionDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(appStateProvider.notifier).completeInspection(
            inspectionId: inspection.id,
            completedDate: result.completedDate,
            notes: result.notes,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Revizie efectuată. Următoarea scadență a fost creată.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolvedCustomerId = customerId;
    final customer = resolvedCustomerId == null
        ? null
        : ref.watch(customerByIdProvider(resolvedCustomerId));
    final service = ref.watch(trackedServiceByIdProvider(serviceId));
    final history = ref.watch(inspectionsForTrackedServiceProvider(serviceId));
    final current = currentOpenInspection(history, serviceId);
    final padding = contentPaddingFor(context);

    if (service == null) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.search_off_outlined,
            title: 'Serviciu negăsit',
          ),
        ),
      );
    }

    final temporal = current == null ? null : statusForDate(current.dueDate);
    final days = current == null ? null : daysRemainingUntil(current.dueDate);
    final backPath = _backPath(service);
    final backLabel = service.isOwnObligation
        ? 'Înapoi la locație'
        : 'Înapoi la client';
    final locationLabel = trackedServiceLocationLabel(service);
    final subtitle = customer?.companyName ??
        (locationLabel.isNotEmpty ? locationLabel : 'Serviciu propriu');

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          PageHeader(
            title: service.title,
            subtitle: subtitle,
            actions: [
              OutlinedButton.icon(
                onPressed: () => context.go(backPath),
                icon: const Icon(Icons.arrow_back),
                label: Text(backLabel),
              ),
              OutlinedButton.icon(
                onPressed: () => _deleteService(context, ref, service),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Șterge'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PreferredProviderSection(service: service),
          const SizedBox(height: 16),
          ServiceContractSection(service: service),
          const SizedBox(height: 16),
          ServiceRequestSection(service: service),
          const SizedBox(height: 16),
          ProviderReviewSection(service: service),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(
                  label: 'Tip serviciu',
                  value: service.serviceTypeName.isEmpty
                      ? '—'
                      : service.serviceTypeName,
                ),
                _InfoRow(
                  label: 'Locație',
                  value: () {
                    final label = trackedServiceLocationLabel(service);
                    return label.isEmpty ? '—' : label;
                  }(),
                ),
                _InfoRow(
                  label: 'Periodicitate',
                  value: '${service.recurrenceMonths} luni',
                ),
                _InfoRow(
                  label: 'Zile notificare',
                  value: '${service.notificationDays}',
                ),
                if (service.notes.isNotEmpty)
                  _InfoRow(label: 'Observații', value: service.notes),
                const Divider(height: 28),
                if (current != null) ...[
                  _InfoRow(
                    label: 'Următoarea scadență',
                    value: formatDate(current.dueDate),
                  ),
                  if (days != null)
                    _InfoRow(
                      label: 'Zile rămase',
                      value: daysRemainingLabel(days),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (temporal != null) StatusBadge(status: temporal),
                      OperationalBadge(status: current.status),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Acțiune recomandată',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (current.status ==
                          InspectionOperationalStatus.toContact)
                        FilledButton.icon(
                          onPressed: () => _contact(context, ref, current),
                          icon: const Icon(Icons.phone_forwarded_outlined),
                          label: const Text('Contactează'),
                        ),
                      if (current.status ==
                              InspectionOperationalStatus.contacted ||
                          current.status ==
                              InspectionOperationalStatus.toContact)
                        OutlinedButton.icon(
                          onPressed: () => _schedule(context, ref, current),
                          icon: const Icon(Icons.event_available_outlined),
                          label: const Text('Programează'),
                        ),
                      if (current.status ==
                              InspectionOperationalStatus.scheduled ||
                          current.status ==
                              InspectionOperationalStatus.contacted)
                        FilledButton.icon(
                          onPressed: () => _complete(context, ref, current),
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Marchează efectuat'),
                        ),
                      if (current.status ==
                              InspectionOperationalStatus.scheduled &&
                          current.scheduledDate != null)
                        Text(
                          'Programat: ${formatDateTime(current.scheduledDate!)}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                    ],
                  ),
                ] else
                  const Text(
                    'Nu există o inspecție deschisă pentru acest serviciu.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Istoric revizii',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (history.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.history,
                title: 'Nicio revizie în istoric',
              ),
            )
          else
            SectionCard(
              padding: EdgeInsets.zero,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: history.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = history[index];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    title: Text(
                      'Scadență ${formatDate(item.dueDate)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        if (item.scheduledDate != null)
                          Text(
                            'Programat: ${formatDateTime(item.scheduledDate!)}',
                          ),
                        if (item.completedDate != null)
                          Text(
                            'Efectuat: ${formatDate(item.completedDate!)}',
                          ),
                        if (item.contactNotes.isNotEmpty)
                          Text('Contact: ${item.contactNotes}'),
                        if (item.notes.isNotEmpty) Text(item.notes),
                      ],
                    ),
                    trailing: OperationalBadge(status: item.status),
                  );
                },
              ),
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
