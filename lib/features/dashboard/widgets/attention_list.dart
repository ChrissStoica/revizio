import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/revision_status.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/inspection_operational_status.dart';
import '../../../models/tracked_service.dart';
import '../../../models/tracked_service_overview.dart';

class AttentionList extends StatelessWidget {
  const AttentionList({
    super.key,
    required this.items,
    required this.onViewCustomer,
    required this.onPrimaryAction,
    required this.onOpenDetails,
  });

  final List<TrackedServiceOverview> items;
  final void Function(String customerId) onViewCustomer;
  final void Function(TrackedServiceOverview overview) onPrimaryAction;
  final void Function(TrackedServiceOverview overview) onOpenDetails;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useTable = constraints.maxWidth >= 900;
        if (useTable) {
          return _AttentionTable(
            items: items,
            onViewCustomer: onViewCustomer,
            onPrimaryAction: onPrimaryAction,
            onOpenDetails: onOpenDetails,
          );
        }
        return _AttentionCards(
          items: items,
          onViewCustomer: onViewCustomer,
          onPrimaryAction: onPrimaryAction,
          onOpenDetails: onOpenDetails,
        );
      },
    );
  }
}

String? primaryActionLabel(InspectionOperationalStatus? status) {
  switch (status) {
    case InspectionOperationalStatus.toContact:
      return 'Contactează';
    case InspectionOperationalStatus.contacted:
      return 'Programează';
    case InspectionOperationalStatus.scheduled:
      return 'Efectuat';
    case InspectionOperationalStatus.completed:
    case InspectionOperationalStatus.cancelled:
    case null:
      return null;
  }
}

class _AttentionTable extends StatelessWidget {
  const _AttentionTable({
    required this.items,
    required this.onViewCustomer,
    required this.onPrimaryAction,
    required this.onOpenDetails,
  });

  final List<TrackedServiceOverview> items;
  final void Function(String customerId) onViewCustomer;
  final void Function(TrackedServiceOverview overview) onPrimaryAction;
  final void Function(TrackedServiceOverview overview) onOpenDetails;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: MediaQuery.sizeOf(context).width > 900
              ? MediaQuery.sizeOf(context).width - 320
              : 900,
        ),
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            AppColors.surface.withValues(alpha: 0.8),
          ),
          columnSpacing: 24,
          horizontalMargin: 20,
          columns: const [
            DataColumn(label: Text('Client')),
            DataColumn(label: Text('Serviciu')),
            DataColumn(label: Text('Scadență')),
            DataColumn(label: Text('Zile')),
            DataColumn(label: Text('Temporal')),
            DataColumn(label: Text('Operațional')),
            DataColumn(label: Text('Acțiuni')),
          ],
          rows: [
            for (final item in items) _buildRow(item),
          ],
        ),
      ),
    );
  }

  DataRow _buildRow(TrackedServiceOverview item) {
    final days = item.daysRemaining ?? 0;
    final temporal = item.temporalStatus ?? RevisionStatus.active;
    final operational = item.operationalStatus;
    final action = primaryActionLabel(operational);

    return DataRow(
      cells: [
        DataCell(
          Text(
            item.customer?.companyName ?? '—',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        DataCell(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.service.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (trackedServiceLocationLabel(item.service).isNotEmpty)
                Text(
                  trackedServiceLocationLabel(item.service),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        DataCell(
          Text(item.dueDate == null ? '—' : formatDate(item.dueDate!)),
        ),
        DataCell(Text(daysRemainingLabel(days))),
        DataCell(StatusBadge(status: temporal)),
        DataCell(
          operational == null
              ? const Text('—')
              : OperationalBadge(status: operational),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HoverIconButton(
                icon: Icons.visibility_outlined,
                tooltip: 'Vezi client',
                onPressed: () => onViewCustomer(item.service.customerId ?? ''),
              ),
              if (action != null)
                TextButton(
                  onPressed: () => onPrimaryAction(item),
                  child: Text(action),
                ),
              HoverIconButton(
                icon: Icons.open_in_new,
                tooltip: 'Detalii serviciu',
                onPressed: () => onOpenDetails(item),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AttentionCards extends StatelessWidget {
  const _AttentionCards({
    required this.items,
    required this.onViewCustomer,
    required this.onPrimaryAction,
    required this.onOpenDetails,
  });

  final List<TrackedServiceOverview> items;
  final void Function(String customerId) onViewCustomer;
  final void Function(TrackedServiceOverview overview) onPrimaryAction;
  final void Function(TrackedServiceOverview overview) onOpenDetails;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];
        final days = item.daysRemaining ?? 0;
        final temporal = item.temporalStatus ?? RevisionStatus.active;
        final operational = item.operationalStatus;
        final action = primaryActionLabel(operational);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
            color: AppColors.surface,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.customer?.companyName ?? '—',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  StatusBadge(status: temporal),
                ],
              ),
              const SizedBox(height: 8),
              Text(item.service.title),
              if (trackedServiceLocationLabel(item.service).isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  trackedServiceLocationLabel(item.service),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                item.dueDate == null
                    ? 'Fără scadență'
                    : 'Expiră ${formatDate(item.dueDate!)} · ${daysRemainingLabel(days)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (operational != null) ...[
                const SizedBox(height: 8),
                OperationalBadge(status: operational),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () =>
                        onViewCustomer(item.service.customerId ?? ''),
                    child: const Text('Client'),
                  ),
                  if (action != null)
                    FilledButton(
                      onPressed: () => onPrimaryAction(item),
                      child: Text(action),
                    ),
                  TextButton(
                    onPressed: () => onOpenDetails(item),
                    child: const Text('Detalii'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
