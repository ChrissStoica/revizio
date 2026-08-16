import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/service_requests/service_request_status.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/service_request.dart';
import '../../navigation/app_router.dart';
import '../../providers/auth_providers.dart';
import '../../providers/service_requests_providers.dart';
import '../../providers/workspace_providers.dart';

class ServiceRequestsInboxPage extends ConsumerWidget {
  const ServiceRequestsInboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final providerMode = ref.watch(isProviderWorkspaceProvider);
    final state = ref.watch(serviceRequestsProvider);
    final dateFmt = DateFormat('dd.MM.yyyy HH:mm');

    if (!cloud) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.inbox_outlined,
            title: 'Cereri servicii',
            subtitle: 'Disponibil doar în modul cloud.',
          ),
        ),
      );
    }

    if (company == null || !company.isProvider || !providerMode) {
      return ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.inbox_outlined,
            title: 'Cereri servicii',
            subtitle: company?.isProvider != true
                ? 'Disponibil pentru firme prestatoare.'
                : 'Comută pe workspace-ul Prestator pentru a vedea cererile.',
          ),
        ),
      );
    }

    final inbox = state.forProviderInbox(company.id);

    return ColoredBox(
      color: AppColors.surface,
      child: RefreshIndicator(
        onRefresh: () => ref.read(serviceRequestsProvider.notifier).refresh(),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
            const PageHeader(
              title: 'Cereri servicii',
              subtitle:
                  'Cereri primite de la beneficiari Revizio (fără marketplace).',
            ),
            const SizedBox(height: 16),
            if (state.loading && inbox.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (inbox.isEmpty)
              const EmptyState(
                icon: Icons.inbox_outlined,
                title: 'Nicio cerere',
                subtitle: 'Când un beneficiar solicită un serviciu, apare aici.',
              )
            else
              for (final req in inbox) ...[
                _RequestCard(
                  request: req,
                  dateFmt: dateFmt,
                  saving: state.saving,
                ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({
    required this.request,
    required this.dateFmt,
    required this.saving,
  });

  final ServiceRequest request;
  final DateFormat dateFmt;
  final bool saving;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            request.serviceTitle.isEmpty ? 'Serviciu' : request.serviceTitle,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            'De la: ${request.beneficiaryDisplayName.isEmpty ? 'Beneficiar' : request.beneficiaryDisplayName}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            'Status: ${request.status.labelRo}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Data solicitată: ${dateFmt.format(request.requestedAt.toLocal())}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (request.proposedAt != null)
            Text(
              'Data propusă: ${dateFmt.format(request.proposedAt!.toLocal())}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          if (request.beneficiaryMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Mesaj: ${request.beneficiaryMessage}'),
          ],
          if (request.status == ServiceRequestStatus.sent) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          try {
                            await ref
                                .read(serviceRequestsProvider.notifier)
                                .accept(request);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Cerere acceptată — inspecția beneficiarului a fost programată.',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          } catch (_) {}
                        },
                  child: const Text('Acceptă'),
                ),
                OutlinedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final msg = await _askMessage(
                            context,
                            title: 'Refuză cererea',
                          );
                          if (msg == null) return;
                          try {
                            await ref
                                .read(serviceRequestsProvider.notifier)
                                .reject(request, message: msg);
                          } catch (_) {}
                        },
                  child: const Text('Refuză'),
                ),
                OutlinedButton(
                  onPressed: saving
                      ? null
                      : () => _propose(context, ref, request),
                  child: const Text('Propune altă dată'),
                ),
              ],
            ),
          ] else if (request.status ==
              ServiceRequestStatus.rescheduleProposed) ...[
            const SizedBox(height: 12),
            const Text(
              'Aștepți răspunsul beneficiarului la data propusă.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: saving
                      ? null
                      : () => _propose(context, ref, request),
                  child: const Text('Propune altă dată'),
                ),
                OutlinedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final msg = await _askMessage(
                            context,
                            title: 'Refuză cererea',
                          );
                          if (msg == null) return;
                          try {
                            await ref
                                .read(serviceRequestsProvider.notifier)
                                .reject(request, message: msg);
                          } catch (_) {}
                        },
                  child: const Text('Refuză'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _propose(
    BuildContext context,
    WidgetRef ref,
    ServiceRequest request,
  ) async {
    final result = await showDialog<({DateTime when, String message})>(
      context: context,
      builder: (context) => _ProposeDateDialog(
        initial: request.requestedAt.toLocal(),
      ),
    );
    if (result == null) return;
    try {
      await ref.read(serviceRequestsProvider.notifier).proposeDate(
            request,
            proposedAt: result.when,
            message: result.message,
          );
    } catch (_) {}
  }

  Future<String?> _askMessage(BuildContext context, {required String title}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Mesaj (opțional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anulează'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Confirmă'),
          ),
        ],
      ),
    );
  }
}

class _ProposeDateDialog extends StatefulWidget {
  const _ProposeDateDialog({required this.initial});

  final DateTime initial;

  @override
  State<_ProposeDateDialog> createState() => _ProposeDateDialogState();
}

class _ProposeDateDialogState extends State<_ProposeDateDialog> {
  late DateTime _date;
  late TimeOfDay _time;
  final _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    _date = DateTime(
      widget.initial.year,
      widget.initial.month,
      widget.initial.day,
    );
    _time = TimeOfDay(hour: widget.initial.hour, minute: widget.initial.minute);
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Propune altă dată'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(DateFormat('dd.MM.yyyy').format(_date)),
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
            title: Text(_time.format(context)),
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
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Mesaj'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: () {
            final when = DateTime(
              _date.year,
              _date.month,
              _date.day,
              _time.hour,
              _time.minute,
            );
            Navigator.pop(
              context,
              (when: when, message: _message.text.trim()),
            );
          },
          child: const Text('Trimite propunerea'),
        ),
      ],
    );
  }
}
