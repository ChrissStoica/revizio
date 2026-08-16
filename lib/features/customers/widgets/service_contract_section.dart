import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/tracked_service.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/service_contracts_providers.dart';
import '../../../providers/workspace_providers.dart';

/// Shows active/draft contract linked to this tracked service, if any.
class ServiceContractSection extends ConsumerWidget {
  const ServiceContractSection({super.key, required this.service});

  final TrackedService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final beneficiary = ref.watch(isBeneficiaryWorkspaceProvider);

    final show = service.isOwnObligation &&
        (company?.isBeneficiary ?? false) &&
        (beneficiary || service.isOwnObligation);
    if (!show) return const SizedBox.shrink();

    if (!cloud) {
      return const SizedBox.shrink();
    }

    final contract = ref.watch(contractForTrackedServiceProvider(service.id));
    if (contract == null) return const SizedBox.shrink();

    final dateFmt = DateFormat('dd.MM.yyyy');
    final life = contract.lifecycle();

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Contract',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Contract ${life.labelRo.toLowerCase()} cu '
            '${contract.providerDisplayName.isEmpty ? 'prestator' : contract.providerDisplayName}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (contract.endDate != null) ...[
            const SizedBox(height: 4),
            Text(
              'Valabil până la ${dateFmt.format(contract.endDate!)}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (contract.renewalHintDate != null) ...[
            const SizedBox(height: 4),
            Text(
              'Se reînnoiește la ${dateFmt.format(contract.renewalHintDate!)} '
              '(afișare — fără generare automată de contract)',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
