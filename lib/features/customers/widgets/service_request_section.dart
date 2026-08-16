import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/service_requests/service_request_status.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/preferred_provider.dart';
import '../../../models/service_request.dart';
import '../../../models/tracked_service.dart';
import '../../../models/tracked_service_overview.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/preferred_providers_providers.dart';
import '../../../providers/service_requests_providers.dart';
import '../../../providers/workspace_providers.dart';

/// Beneficiary actions to request service from preferred provider.
class ServiceRequestSection extends ConsumerWidget {
  const ServiceRequestSection({super.key, required this.service});

  final TrackedService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final beneficiaryWorkspace = ref.watch(isBeneficiaryWorkspaceProvider);
    final prefs = ref.watch(preferredProvidersProvider);
    final requests = ref.watch(serviceRequestsProvider);

    final show = service.isOwnObligation &&
        (company?.isBeneficiary ?? false) &&
        (beneficiaryWorkspace || service.isOwnObligation);
    if (!show) return const SizedBox.shrink();

    if (!cloud) {
      return const SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cerere de serviciu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'Disponibil doar în modul cloud.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final typeId = service.serviceTypeId;
    final preferred = typeId == null
        ? null
        : resolvePreferredProvider(
            items: prefs.items,
            beneficiaryServiceTypeId: typeId,
            locationId: service.locationId,
          );

    final history =
        ref.watch(inspectionsForTrackedServiceProvider(service.id));
    final current = currentOpenInspection(history, service.id);

    if (preferred == null || current == null) {
      return SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cerere de serviciu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              preferred == null
                  ? 'Setează mai întâi „Prestatorul meu” pentru a solicita serviciul.'
                  : 'Nu există o inspecție deschisă pentru această cerere.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final active = activeRequestFor(
      items: requests.items,
      inspectionId: current.id,
      providerCompanyId: preferred.providerCompanyId,
    );
    final dateFmt = DateFormat('dd.MM.yyyy HH:mm');

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cerere de serviciu',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Către: ${preferred.providerDisplayName.isEmpty ? 'Prestator' : preferred.providerDisplayName}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (active == null) ...[
            const Text(
              'Trimite o cerere către prestatorul preferat. Nu se creează '
              'automat la scadență.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: requests.saving
                  ? null
                  : () => _create(
                        context,
                        ref,
                        preferred: preferred,
                        inspectionId: current.id,
                      ),
              icon: const Icon(Icons.send_outlined),
              label: const Text('Solicită serviciul'),
            ),
          ] else ...[
            Text(
              'Status: ${active.status.labelRo}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Solicitat: ${dateFmt.format(active.requestedAt.toLocal())}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (active.proposedAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Propus: ${dateFmt.format(active.proposedAt!.toLocal())}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            if (active.providerMessage.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Mesaj prestator: ${active.providerMessage}'),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (active.status == ServiceRequestStatus.rescheduleProposed)
                  FilledButton(
                    onPressed: requests.saving
                        ? null
                        : () async {
                            try {
                              await ref
                                  .read(serviceRequestsProvider.notifier)
                                  .accept(active);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Dată acceptată — inspecția a fost programată.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } catch (_) {}
                          },
                    child: const Text('Acceptă data propusă'),
                  ),
                if (active.status == ServiceRequestStatus.sent ||
                    active.status == ServiceRequestStatus.rescheduleProposed)
                  TextButton(
                    onPressed: requests.saving
                        ? null
                        : () async {
                            try {
                              await ref
                                  .read(serviceRequestsProvider.notifier)
                                  .cancel(active);
                            } catch (_) {}
                          },
                    child: const Text('Anulează cererea'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _create(
    BuildContext context,
    WidgetRef ref, {
    required PreferredProvider preferred,
    required String inspectionId,
  }) async {
    final result = await showDialog<({DateTime when, String message})>(
      context: context,
      builder: (context) => const _CreateServiceRequestDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(serviceRequestsProvider.notifier).createRequest(
            trackedServiceId: service.id,
            serviceInspectionId: inspectionId,
            providerCompanyId: preferred.providerCompanyId,
            requestedAt: result.when,
            beneficiaryMessage: result.message,
            locationId: service.locationId,
            beneficiaryServiceTypeId: service.serviceTypeId,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cererea a fost trimisă prestatorului.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _CreateServiceRequestDialog extends StatefulWidget {
  const _CreateServiceRequestDialog();

  @override
  State<_CreateServiceRequestDialog> createState() =>
      _CreateServiceRequestDialogState();
}

class _CreateServiceRequestDialogState
    extends State<_CreateServiceRequestDialog> {
  late DateTime _date;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  final _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day).add(const Duration(days: 3));
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  DateTime get _combined => DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Solicită serviciul'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Data dorită'),
              subtitle: Text(DateFormat('dd.MM.yyyy').format(_date)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ora'),
              subtitle: Text(_time.format(context)),
              trailing: const Icon(Icons.schedule),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (picked != null) setState(() => _time = picked);
              },
            ),
            TextField(
              controller: _message,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mesaj (opțional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            (when: _combined, message: _message.text.trim()),
          ),
          child: const Text('Trimite'),
        ),
      ],
    );
  }
}
